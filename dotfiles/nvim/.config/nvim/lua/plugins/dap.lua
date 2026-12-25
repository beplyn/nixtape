-- debuggers from Nix: lldb-dap for C, C++, Rust, Zig; delve for Go; java-debug via jdtls
-- (nvim-jdtls finds main classes on continue)
local dap = require("dap")

if pcall(vim.cmd.packadd, "nvim-jdtls") then
  require("jdtls").setup_dap({ hotcodereplace = "auto" })
end

dap.adapters.lldb = { type = "executable", command = "lldb-dap", name = "lldb" }
dap.adapters.delve = {
  type = "server",
  port = "${port}",
  executable = { command = "dlv", args = { "dap", "-l", "127.0.0.1:${port}" } },
}

-- binary to run, asked each time (build first)
local native = {
  {
    name = "Launch",
    type = "lldb",
    request = "launch",
    program = function()
      return vim.fn.input("Program: ", vim.fn.getcwd() .. "/", "file")
    end,
    cwd = "${workspaceFolder}",
    stopOnEntry = false,
    args = {},
  },
}
for _, ft in ipairs({ "c", "cpp", "rust", "zig" }) do
  dap.configurations[ft] = native
end

dap.configurations.go = {
  { name = "Debug this file", type = "delve", request = "launch", program = "${file}" },
  { name = "Debug this package's tests", type = "delve", request = "launch", mode = "test", program = "./${relativeFileDirname}" },
}
