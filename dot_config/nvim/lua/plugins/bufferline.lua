return {
  "akinsho/bufferline.nvim",
  enabled = false, -- This will disable the plugin
  dependencies = "nvim-tree/nvim-web-devicons",
  config = function()
    require("bufferline").setup({
      options = {
        separator_style = "slant",
        diagnostics = "nvim_lsp",
        hover = {
          enable = false,
          delay = 200,
        },
        custom_filter = function(buf_number)
          -- Check if buffer is modified (unsaved changes)
          return vim.bo[buf_number].modified
        end,
      },
    })
  end,
}
