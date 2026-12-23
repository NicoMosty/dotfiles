return {
  {
    "vhyrro/luarocks.nvim",
    priority = 1001,
    opts = {
      rocks = { "lsqlite3" },
    },
    config = function()
      local home = os.getenv("HOME")
      package.path = package.path .. ";" .. home .. "/.luarocks/share/lua/5.1/?.lua"
      package.cpath = package.cpath .. ";" .. home .. "/.luarocks/lib/lua/5.1/?.so"
    end,
  },
}
