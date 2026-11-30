-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")

-- ~/.config/nvim/lua/config/commands.lua

-- :TypeCheck kör `npm run type-check` och lägger resultatet i quickfix + Trouble
vim.api.nvim_create_user_command("TypeCheck", function()
  local cwd = vim.fn.getcwd()
  vim.notify("Type-check running...", vim.log.levels.INFO)
  vim.system({ "npm", "run", "type-check", "--silent", "--", "--pretty", "false" }, { text = true, cwd = cwd }, function(res)
    vim.schedule(function()
      local lines = vim.split((res.stdout or "") .. (res.stderr or ""), "\n", { trimempty = true })
      vim.fn.setqflist({}, " ", {
        title = "type-check",
        lines = lines,
        efm = "%f(%l\\,%c): %trror TS%n: %m,%f(%l\\,%c): %tarning TS%n: %m",
      })
      local items = vim.tbl_filter(function(i)
        return i.valid == 1
      end, vim.fn.getqflist())
      if #items == 0 then
        vim.notify("Type-check: no errors", vim.log.levels.INFO)
        vim.cmd("cclose")
      else
        vim.notify("Type-check: " .. #items .. " errors", vim.log.levels.WARN)
        vim.cmd("Trouble qflist open")
      end
    end)
  end)
end, { desc = "Run npm type-check into quickfix/Trouble" })

vim.cmd("cabbrev tc TypeCheck")
vim.keymap.set("n", "<leader>ct", "<cmd>TypeCheck<cr>", { desc = "Type-check project" })

-- :CheckStyle kör `npm run check-style` (biome check --write) och laddar om ändrade filer
vim.api.nvim_create_user_command("CheckStyle", function()
  local cwd = vim.fn.getcwd()
  vim.notify("check-style running...", vim.log.levels.INFO)
  vim.system({ "npm", "run", "check-style", "--silent", "--", "--colors=off" }, { text = true, cwd = cwd }, function(res)
    vim.schedule(function()
      vim.cmd("checktime")
      local lines = vim.split((res.stdout or "") .. (res.stderr or ""), "\n", { trimempty = true })
      vim.fn.setqflist({}, " ", {
        title = "check-style",
        lines = lines,
        efm = "%f:%l:%c %m",
      })
      local items = vim.tbl_filter(function(i)
        return i.valid == 1
      end, vim.fn.getqflist())
      if #items == 0 and res.code == 0 then
        vim.notify("check-style: OK", vim.log.levels.INFO)
        vim.cmd("cclose")
      else
        vim.notify("check-style: " .. #items .. " issues", vim.log.levels.WARN)
        vim.cmd("Trouble qflist open")
      end
    end)
  end)
end, { desc = "Run npm check-style into quickfix/Trouble" })

vim.cmd("cabbrev cs CheckStyle")
vim.keymap.set("n", "<leader>cs", "<cmd>CheckStyle<cr>", { desc = "Check style (biome)" })
