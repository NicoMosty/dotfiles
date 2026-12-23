-- return {
--   "nvim-lualine/lualine.nvim",
--   config = function()
--     require("lualine").setup({
--       sections = {
--         lualine_c = {
--           {
--             "filename",
--             path = 1, -- Show full path
--             -- Dynamically change highlight based on window focus
--             color = function()
--               -- Check if the current window is focused
--               if vim.api.nvim_get_current_win() == vim.fn.win_getid() then
--                 return { fg = "#ffcc00", gui = "bold" } -- Highlight for focused window
--               else
--                 return { fg = "#ffffff" } -- Normal color for other windows
--               end
--             end,
--           },
--         },
--       },
--       winbar = {
--         lualine_c = {
--           {
--             "filename",
--             path = 1, -- Show only the filename
--             -- Similar dynamic color logic for winbar
--             color = function()
--               if vim.api.nvim_get_current_win() == vim.fn.win_getid() then
--                 return { fg = "#1e1e1e", bg = "999999", gui = "bold" } -- Highlight for focused window
--               else
--                 return { fg = "#ffffff", bg = "1e1e1e" } -- Normal color for unfocused windows
--               end
--             end,
--           },
--         },
--       },
--       inactive_winbar = {
--         lualine_c = { "filename", path = 1 },
--       },
--     })
--   end,
-- }

return {
  "nvim-lualine/lualine.nvim",
  config = function()
    local function get_color(hl_group, attr)
      local hl = vim.api.nvim_get_hl(0, { name = hl_group, link = true })
      local val = hl[attr]
      if not val then return nil end
      return string.format("#%06x", val)
    end

    require("lualine").setup({
      sections = {
        lualine_c = {
          {
            "filename",
            path = 1, -- Show full path
            -- Dynamically change highlight based on window focus
            color = function()
              -- Check if the current window is focused
              if vim.api.nvim_get_current_win() == vim.fn.win_getid() then
                return { fg = get_color("DiagnosticWarn", "fg") or "#ffcc00", gui = "bold" } -- Highlight for focused window
              else
                return { fg = get_color("StatusLineNC", "fg") or "#ffffff" } -- Normal color for other windows
              end
            end,
          },
        },
      },
      winbar = {
        lualine_c = {
          {
            "filename",
            path = 1, -- Show full path
            -- Similar dynamic color logic for winbar
            color = function()
              if vim.api.nvim_get_current_win() == vim.fn.win_getid() then
                return {
                  fg = get_color("Normal", "fg") or "#1e1e1e",
                  bg = get_color("CursorLine", "bg") or "#999999",
                  gui = "bold",
                } -- Highlight for focused window
              else
                return {
                  fg = get_color("StatusLineNC", "fg") or "#ffffff",
                  bg = get_color("Normal", "bg") or "#1e1e1e",
                } -- Normal color for unfocused windows
              end
            end,
          },
        },
      },
      inactive_winbar = {
        lualine_c = {
          {
            "filename",
            path = 1, -- Show full path
          },
        },
      },
    })
  end,
}
