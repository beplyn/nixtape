-- Plugin sync, run by rebuild: nvim --headless -c "lua require('sync')('sync')", or 'update'.
-- rocks.nvim never calls back when a sync crashes, so this watches its task: errors are printed
-- and Neovim always quits.
return function(operation)
  local nio = require("nio")
  local run = nio.run
  nio.run = function(task)
    return run(task, vim.schedule_wrap(function(ok, err)
      if not ok then
        io.stderr:write(tostring(err), "\n")
      end
      vim.cmd(ok and "qa!" or "1cq")
    end))
  end
  local operations = require("rocks.operations")
  local ok, err = pcall(function()
    if operation == "update" then
      operations.update(nil, { skip_prompts = true })
    else
      operations.sync()
    end
  end)
  nio.run = run
  if not ok then
    io.stderr:write(tostring(err), "\n")
    vim.cmd("1cq")
  end
end
