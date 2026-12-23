-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here
--
--  --  See `:help wincmd` for a list of all window commands
--  vim.keymap.set("n", "<C-h>", "<C-w><C-h>", { desc = "Move focus to the left window" })
--  vim.keymap.set("n", "<C-l>", "<C-w><C-l>", { desc = "Move focus to the right window" })
--  vim.keymap.set("n", "<C-j>", "<C-w><C-j>", { desc = "Move focus to the lower window" })
--  vim.keymap.set("n", "<C-k>", "<C-w><C-k>", { desc = "Move focus to the upper window" })

local map = LazyVim.safe_keymap_set

map("n", "<C-w><Left>", "<C-w>h", { desc = "Move left" })
map("n", "<C-w><Down>", "<C-w>j", { desc = "Move down" })
map("n", "<C-w><Up>", "<C-w>k", { desc = "Move up" })
map("n", "<C-w><Right>", "<C-w>l", { desc = "Move right" })

-- Highlight when yanking (copying) text
--  Try it with `yap` in normal mode
--  See `:help vim.highlight.on_yank()`
vim.api.nvim_create_autocmd("TextYankPost", {
  desc = "Highlight when yanking (copying) text",
  group = vim.api.nvim_create_augroup("kickstart-highlight-yank", { clear = true }),
  callback = function()
    vim.highlight.on_yank()
  end,
})

-- -- Remap Tab key to switch to the next buffer using :bn
-- vim.keymap.set("n", "<Tab>", ":bn<CR>", { noremap = true, silent = true })
-- -- Remap Shift+Tab key to switch to the previous buffer using :bp
-- vim.keymap.set("n", "<S-Tab>", ":bp<CR>", { noremap = true, silent = true })

-- Remap Ctrl+b to toggle NvimTree with :NvimTreeFindFileToggle
vim.keymap.set("n", "<C-n>", ":NvimTreeFindFileToggle<CR>", { noremap = true, silent = true })

-- Map <Esc> to <C-\><C-n> in terminal mode
vim.keymap.set("t", "<Esc>", "<C-\\><C-n>", { desc = "Exit terminal mode" })

-- ================== Zettelkasten Keymaps ==================================
vim.keymap.set("n", "<leader>z", function()
  print("Zettelkasten menu: d = Daily Log, D = Open Log, s = Search Log")
end, { desc = "Zettelkasten menu" })

vim.keymap.set("n", "<leader>zd", function()
  require("custom.dailylog").append_to_daily()
end, { desc = "Log Daily Entry" })

vim.keymap.set("n", "<leader>zD", function()
  require("custom.dailylog").open_daily()
end, { desc = "Open Today's Daily Log" })

vim.keymap.set("n", "<leader>zs", function()
  require("custom.dailylog").list_entries_by_symbol()
end, { desc = "List Daily Entries by Symbol" })
