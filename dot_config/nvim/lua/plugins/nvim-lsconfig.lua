return {
  "neovim/nvim-lspconfig",
  opts = {
    servers = {
      clangd = {
        cmd = { "clangd", "--compile-commands-dir=./build" },
      },
    },
    -- You can add more settings related to LSP if needed
  },
}
