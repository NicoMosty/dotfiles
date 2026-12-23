-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")

--
--
--
--
--
--
--
--
--
--
--
--
--
--
--
--
--
--
-- ================== Zettelkasten ==================================
-- Commands (Keymaps have been moved to keymaps.lua)

vim.api.nvim_create_user_command("ZkDailyLog", function()
  require("custom.dailylog").append_to_daily()
end, { desc = "Log Daily Entry" })

vim.api.nvim_create_user_command("ZkDailyLogOpen", function()
  require("custom.dailylog").open_daily()
end, { desc = "Open Today's Daily Log" })

vim.api.nvim_create_user_command("ZkDailySearch", function()
  require("custom.dailylog").list_entries_by_symbol()
end, { desc = "Search daily notes by symbol" })

-- =========== memos =============

-- vim.keymap.set("n", "<leader>zm", require("custom.memos").prompt_and_create_card, { desc = "Create Memo Card" })
-- vim.keymap.set(
--   "n",
--   "<leader>zM",
--   require("custom.memos").filter_cards_by_type_and_topic,
--   { desc = "Search Memo Cards" }
-- )
