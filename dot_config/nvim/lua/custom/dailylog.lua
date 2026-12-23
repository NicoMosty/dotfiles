local M = {}

-- Set your custom root directory here:
local root_dir = vim.fn.expand("~/Zettelkasten/daily")

local symbols = {
  { symbol = "#🟢", label = "Task - A to-do item" },
  { symbol = "#🗒️", label = "Note - A general note" },
  { symbol = "#⭐", label = "Important - Highlighted point" },
  { symbol = "#🔍", label = "Research - Needs investigation" },
  { symbol = "#💡", label = "Idea - A creative thought" },
}

local function get_today_path(root_dir)
  local now = os.date("*t")
  local year = os.date("%Y", os.time(now))
  local month = os.date("%m", os.time(now))
  local day = os.date("%d", os.time(now))
  local folder_path = string.format("%s/%s/%s", root_dir, year, month)
  local file_path = string.format("%s/%s/%s/%s.qmd", root_dir, year, month, day)
  return folder_path, file_path
end

function M.append_to_daily()
  local choices = {}
  for _, opt in ipairs(symbols) do
    table.insert(choices, opt.symbol .. " " .. opt.label)
  end

  vim.ui.select(choices, { prompt = "Select type:" }, function(choice)
    if not choice then
      print("Cancelled.")
      return
    end

    local selected_symbol = choice:match("^(#%S+)")
    if not selected_symbol then
      print("Error: Could not parse symbol.")
      return
    end

    vim.ui.input({ prompt = "Enter your message: " }, function(message)
      if not message or message == "" then
        return
      end

      local now = os.date("*t")
      local now_hour = os.date("%H:%M", os.time(now))
      local long_date = os.date("%d/%m/%Y", os.time(now))

      local folder_path, file_path = get_today_path(root_dir)
      vim.fn.mkdir(folder_path, "p")
      local is_new = vim.fn.filereadable(file_path) == 0

      if is_new then
        local file = io.open(file_path, "w")
        file:write(string.format(
          [[
---
date: %s
keywords: ['daily']
---

## ✅ What did I accomplish today?

## 🧠 What did I learn?

## 🧭 What challenges did I face?

## 💡 Ideas or thoughts that came up

## 🔄 What will I improve or do differently tomorrow?

---

]],
          long_date
        ))
        file:close()
      end

      local file = io.open(file_path, "a")
      file:write(string.format("- [ ] [%s] %s : %s\n", now_hour, selected_symbol, message))
      file:close()

      print("✅ Entry added to " .. file_path)
    end)
  end)
end

function M.open_daily()
  local folder_path, file_path = get_today_path(root_dir)
  vim.fn.mkdir(folder_path, "p")

  if vim.fn.filereadable(file_path) == 0 then
    local now = os.date("*t")
    local long_date = os.date("%d/%m/%Y", os.time(now))
    local file = io.open(file_path, "w")
    file:write(string.format(
      [[
---
date: %s
keywords: ['daily']
---

## ✅ What did I accomplish today?

## 🧠 What did I learn?

## 🧭 What challenges did I face?

## 💡 Ideas or thoughts that came up

## 🔄 What will I improve or do differently tomorrow?

---

]],
      long_date
    ))
    file:close()
  end

  vim.cmd("edit " .. file_path)
end

-- =============== SEARCH ========================

function M.list_entries_by_symbol()
  if vim.fn.isdirectory(root_dir) == 0 then
    vim.notify("Error: El directorio de notas diarias no existe: " .. root_dir, vim.log.levels.ERROR)
    return
  end

  local choices = {}
  for _, opt in ipairs(symbols) do
    table.insert(choices, opt.symbol .. " " .. opt.label)
  end

  vim.ui.select(choices, { prompt = "Filter by type:" }, function(choice)
    if not choice then
      print("Cancelled.")
      return
    end

    local selected_symbol = choice:match("^(#%S+)")
    if not selected_symbol then
      print("Error: Could not parse symbol.")
      return
    end

    vim.ui.input({ prompt = "Enter date filter (YYYY/MM, or leave empty): " }, function(date_filter)
      local results = {}
      local scan = vim.uv.fs_scandir
      local function scan_dir(dir)
        local handle = scan(dir)
        if not handle then
          return
        end
        while true do
          local name, typ = vim.uv.fs_scandir_next(handle)
          if not name then
            break
          end
          local path = dir .. "/" .. name
          if typ == "directory" then
            scan_dir(path)
          elseif typ == "file" and name:match("%.qmd$") then
            local lines = {}
            local ok, _ = pcall(function()
              for line in io.lines(path) do
                table.insert(lines, line)
              end
            end)
            if ok then
              local day, month, year
              for _, l in ipairs(lines) do
                local d, m, y = l:match("^date:%s*(%d%d)/(%d%d)/(%d%d%d%d)")
                if d and m and y then
                  day, month, year = d, m, y
                  break
                end
              end
              if year and month then
                local match = true
                if date_filter and date_filter ~= "" then
                  match = (year .. "/" .. month) == date_filter
                end
                if match then
                  for _, line in ipairs(lines) do
                    if line:find(selected_symbol, 1, true) then
                      local display_date = string.format("%s/%s/%s", day, month, year)
                      table.insert(results, { text = string.format("[%s] %s", display_date, line), file = path })
                    end
                  end
                end
              end
            end
          end
        end
      end

      scan_dir(root_dir)

      if #results == 0 then
        print("No entries found for " .. selected_symbol)
        return
      end

      local display = {}
      for _, item in ipairs(results) do
        table.insert(display, item.text)
      end

      vim.ui.select(display, { prompt = "Select entry to open:" }, function(selected)
        if not selected then
          return
        end
        for _, item in ipairs(results) do
          if item.text == selected then
            vim.cmd("edit " .. item.file)
            break
          end
        end
      end)
    end)
  end)
end

-- ===============================================

return M
