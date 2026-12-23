-- Enhanced GitHub Copilot integration for Neovim
--
-- ARGS:
-- - plenary.nvim: A Lua utility library for Neovim plugins
-- - nvim-treesitter: Neovim Treesitter configurations and abstraction layer
-- - copilot-lsp: Optional LSP integration for GitHub Copilot (NES functionality)

return {
  "zbirenbaum/copilot.lua",
  dependencies = {
    "nvim-lua/plenary.nvim",
    "nvim-treesitter/nvim-treesitter",
  },
  cmd = "Copilot",
  event = "InsertEnter",
  opts = {
    panel = {
      enabled = false,
    },
    suggestion = {
      enabled = true,
      auto_trigger = true,
      debounce = 75,
      keymap = {
        accept = "<M-l>", -- Alt+L to accept
        accept_word = false,
        accept_line = false,
        next = "<M-]>", -- Alt+] for next suggestion
        prev = "<M-[>", -- Alt+[ for previous suggestion
        dismiss = "<C-]>", -- Ctrl+] to dismiss
      },
    },
    filetypes = {
      yaml = false,
      markdown = false,
      help = false,
      gitcommit = false,
      gitrebase = false,
      hgcommit = false,
      svn = false,
      cvs = false,
      ["."] = false,
    },
    copilot_node_command = "node",
    server_opts_overrides = {},
  },
}
