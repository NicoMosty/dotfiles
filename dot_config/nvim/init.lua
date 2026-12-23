-- bootstrap lazy.nvim, LazyVim and your plugins
require("config.lazy")

-- Load dynamic Matugen color theme if available
pcall(require, "config.matugen")

-- Apply transparency to the main background, floating windows, and plugins
local function apply_transparency()
  local groups = {
    "Normal",
    "NormalNC",
    "NormalFloat",
    "FloatBorder",
    "LazyNormal",
    "MasonNormal",
    "TelescopeNormal",
    "TelescopeBorder",
    "TelescopePromptNormal",
    "TelescopePromptBorder",
    "TelescopeResultsNormal",
    "TelescopeResultsBorder",
    "TelescopePreviewNormal",
    "TelescopePreviewBorder",
    "NvimTreeNormal",
    "NvimTreeNormalNC",
    "WhichKey",
    "WhichKeyBorder",
    "WhichKeyNormal",
    "WhichKeyFloat",
    "WhichKeyDesc",
    "WhichKeyGroup",
    "WhichKeySeparator",
    "SignColumn",
    "FoldColumn",
    "MsgArea",
  }
  for _, group in ipairs(groups) do
    local ok, hl = pcall(vim.api.nvim_get_hl, 0, { name = group, link = false })
    if ok then
      hl.bg = "NONE"
      hl.ctermbg = "NONE"
      vim.api.nvim_set_hl(0, group, hl)
    end
  end
end

-- Run on startup (after Matugen)
apply_transparency()

-- Also run whenever the colorscheme changes
vim.api.nvim_create_autocmd("ColorScheme", {
  pattern = "*",
  callback = apply_transparency,
})
