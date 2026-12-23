-- terminal.lua
-- Minimal standalone config for running Neovim as a terminal multiplexer
-- Usage: nvim -u terminal.lua -c terminal
--
-- Features:
--   - Transparent editor background
--   - Clean statusline (gray background, black text)
--   - Mode indicator (NORMAL, INSERT, TERMINAL, etc.)
--   - Terminal keymaps (ESC exits terminal mode, C-h/j/k/l moves between splits)
--   - Yank highlight (flash yanked text)
--   - Starts terminal buffers in insert mode
--
-- Perfect for use inside tmux, Zellij, or Kitty.

-- ══════════════════════════════════════
-- VISUAL OPTIONS
-- ══════════════════════════════════════
vim.opt.termguicolors = true
vim.g.colorscheme = "monokai"

-- Transparent background (Normal + EndOfBuffer only)
vim.api.nvim_create_autocmd("ColorScheme", {
  pattern = "*",
  callback = function()
    vim.cmd([[
      hi Normal       guibg=NONE ctermbg=NONE
      hi EndOfBuffer  guibg=NONE ctermbg=NONE
    ]])
  end,
})

-- Apply transparency immediately
vim.cmd([[
  hi Normal       guibg=NONE ctermbg=NONE
  hi EndOfBuffer  guibg=NONE ctermbg=NONE
]])

-- Statusline colors (light gray background + black text)
vim.cmd([[
  hi StatusLine   guibg=#d3d3d3 guifg=#000000 ctermbg=252 ctermfg=0
  hi StatusLineNC guibg=#aaaaaa guifg=#444444 ctermbg=248 ctermfg=238
]])

-- ══════════════════════════════════════
-- CORE OPTIONS
-- ══════════════════════════════════════
local opt = vim.opt
opt.autowrite = true -- Auto-write before :next/:make etc.
opt.clipboard = vim.env.SSH_TTY and "" or "unnamedplus" -- Sync clipboard unless SSH
opt.showmode = false -- Hide default "-- INSERT --"
opt.laststatus = 2 -- Always show statusline

-- ══════════════════════════════════════
-- TERMINAL KEYMAPS
-- ══════════════════════════════════════
vim.keymap.set("t", "<Esc>", "<C-\\><C-n>", { desc = "Exit terminal mode" })
vim.keymap.set("t", "<C-h>", [[<Cmd>wincmd h<CR>]], { desc = "Move left" })
vim.keymap.set("t", "<C-j>", [[<Cmd>wincmd j<CR>]], { desc = "Move down" })
vim.keymap.set("t", "<C-k>", [[<Cmd>wincmd k<CR>]], { desc = "Move up" })
vim.keymap.set("t", "<C-l>", [[<Cmd>wincmd l<CR>]], { desc = "Move right" })

-- Optional: quit with `q` in normal mode (like a terminal app)
vim.keymap.set("n", "q", ":qa!<CR>", { silent = true })

-- ══════════════════════════════════════
-- AUTO-COMMANDS
-- ══════════════════════════════════════
-- Start terminal buffers in insert mode
vim.api.nvim_create_autocmd("TermOpen", {
  pattern = "*",
  callback = function()
    vim.cmd("startinsert")
  end,
})

-- Highlight yanked text briefly
vim.api.nvim_create_autocmd("TextYankPost", {
  desc = "Briefly highlight yanked text",
  group = vim.api.nvim_create_augroup("YankHighlight", { clear = true }),
  callback = function()
    vim.highlight.on_yank({
      higroup = "IncSearch", -- highlight group (yellow by default)
      timeout = 200, -- duration in ms
    })
  end,
})

-- ══════════════════════════════════════
-- STATUSLINE
-- ══════════════════════════════════════
-- Mode map for readability
local mode_map = {
  n = "NORMAL",
  nt = "NORMAL",
  i = "INSERT",
  v = "VISUAL",
  V = "V-LINE",
  ["\22"] = "V-BLOCK", -- <C-v>
  c = "COMMAND",
  R = "REPLACE",
  t = "TERMINAL",
}

-- Get readable mode name
function _G._mode()
  local m = vim.api.nvim_get_mode().mode
  return mode_map[m] or m
end

-- Sanitize filename (hide ugly "term://..." in terminal buffers)
function _G._filename()
  local name = vim.api.nvim_buf_get_name(0)
  if name == "" then
    return "[No Name]"
  elseif name:match("^term://") then
    return "[Terminal]"
  else
    return vim.fn.fnamemodify(name, ":t")
  end
end

-- Custom statusline: MODE | filename | line:col %progress
vim.opt.statusline = table.concat({
  "%#StatusLine#",
  " %{v:lua._mode()} ", -- Mode (NORMAL, INSERT, TERMINAL...)
  " %{v:lua._filename()} ",
  "%=",
  " %l:%c ", -- Line : Col
  " %p%% ", -- Progress
})
