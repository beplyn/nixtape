-- overseer tasks from the project's CMakePresets.json and CMakeUserPresets.json: configure,
-- build, test and workflow, one per preset (hidden ones left out), run where the file is
local names = { "CMakePresets.json", "CMakeUserPresets.json" }
local kinds = {
  { "configurePresets", { "cmake", "--preset" } },
  { "buildPresets", { "cmake", "--build", "--preset" } },
  { "testPresets", { "ctest", "--preset" } },
  { "workflowPresets", { "cmake", "--workflow", "--preset" } },
}

local function find(dir)
  return vim.fs.find(names, { upward = true, path = dir })[1]
end

---@type overseer.TemplateFileProvider
return {
  cache_key = function(opts)
    return find(opts.dir)
  end,
  generator = function(opts, cb)
    -- no presets here: no tasks, quietly (a message would be a checkhealth warning)
    local found = find(opts.dir)
    if not found or vim.fn.executable("cmake") == 0 then
      return cb({})
    end
    local root = vim.fs.dirname(found)
    local tasks = {}
    for _, name in ipairs(names) do
      local ok, data = pcall(function()
        return vim.json.decode(table.concat(vim.fn.readfile(vim.fs.joinpath(root, name)), "\n"))
      end)
      if ok and type(data) == "table" then
        for _, kind in ipairs(kinds) do
          for _, preset in ipairs(data[kind[1]] or {}) do
            if not preset.hidden then
              local cmd = vim.list_extend(vim.deepcopy(kind[2]), { preset.name })
              table.insert(tasks, {
                name = table.concat(cmd, " "),
                desc = preset.displayName or preset.description,
                builder = function()
                  return { cmd = cmd, cwd = root }
                end,
              })
            end
          end
        end
      end
    end
    cb(tasks)
  end,
}
