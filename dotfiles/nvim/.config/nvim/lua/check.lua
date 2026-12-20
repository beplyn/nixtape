-- Start-up check, run by rebuild after the plugin sync (by hand: nvim --headless -c "lua require('check')").
-- Loads every lazy plugin too, so its config runs, then prints the errors and quits; the exit
-- code is the number of errors.
local errors = {}

-- every plugin in rocks.toml; the lazy ones load now (the rest are skipped)
for name in pairs(require("rocks.api").get_user_rocks()) do
  local ok, err = pcall(require("lz.n").trigger_load, name)
  if not ok then
    table.insert(errors, ("%s: %s"):format(name, err))
  end
end

-- configs that threw (lua/plugins/*.lua)
for _, e in ipairs(require("rocks-config.internal").failed_to_load) do
  table.insert(errors, ("lua/plugins/%s.lua (%s): %s"):format(e[2], e[1], e[3]))
end

-- two config files for one plugin: rocks-config runs neither
for _, d in ipairs(require("rocks-config.internal").duplicate_configs_found) do
  table.insert(errors, ("lua/plugins/%s.lua (%s): a second config for it; neither ran"):format(d[2], d[1]))
end

-- git plugins not at their rocks.toml rev (a sync that couldn't move them)
local packs = vim.fs.joinpath(vim.fn.stdpath("data"), "site", "pack", "rocks")
for name, spec in pairs(require("rocks.api").get_user_rocks()) do
  if spec.git and spec.rev then
    for _, dir in ipairs({ "start", "opt" }) do
      local path = vim.fs.joinpath(packs, dir, name)
      if vim.uv.fs_stat(path) then
        local function rev(ref)
          return vim.trim(vim.system({ "git", "-C", path, "rev-parse", ref .. "^{commit}" }):wait().stdout or "")
        end
        if rev("HEAD") ~= rev(spec.rev) then
          table.insert(errors, ("%s: checked out %s, rocks.toml says %s; run :Rocks sync"):format(name, rev("HEAD"):sub(1, 9), spec.rev))
        end
      end
    end
  end
end

-- treesitter queries that don't fit their parser: those files get Vim's syntax instead
local langs = {}
for _, f in ipairs(vim.api.nvim_get_runtime_file("parser/*.so", true)) do
  langs[vim.fn.fnamemodify(f, ":t:r")] = true
end
for lang in pairs(langs) do
  for _, kind in ipairs({ "highlights", "indents", "injections", "folds", "locals" }) do
    local ok, err = pcall(vim.treesitter.query.get, lang, kind)
    if not ok then
      table.insert(errors, ("treesitter %s/%s: %s"):format(lang, kind, (tostring(err):match("Query error[^\n]*") or tostring(err)):sub(1, 120)))
    end
  end
end

-- everything else: init.lua, lua/config/, plugins' own errors (as messages, or snacks' pop-ups)
for line in vim.gsplit(vim.api.nvim_exec2("messages", { output = true }).output, "\n") do
  if line:match("^E%d+:") or line:match("[Ee]rror") then
    table.insert(errors, line)
  end
end
if Snacks and Snacks.notifier then
  for _, n in ipairs(Snacks.notifier.get_history()) do
    if n.level == "error" or n.level == vim.log.levels.ERROR then
      table.insert(errors, n.msg)
    end
  end
end

for _, e in ipairs(errors) do
  io.stderr:write(e, "\n")
end
vim.cmd(("%dcq"):format(math.min(#errors, 255)))
