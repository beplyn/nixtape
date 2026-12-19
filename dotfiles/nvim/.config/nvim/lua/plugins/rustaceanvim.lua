-- rustaceanvim runs rust-analyzer (from Nix) itself, also for a lone .rs file with no
-- Cargo.toml. It debugs through lldb-dap and gives neotest its Rust adapter.
vim.g.rustaceanvim = {
  server = {
    capabilities = require("blink.cmp").get_lsp_capabilities(),
    on_attach = function(_, buf)
      local function map(lhs, cmd, desc)
        vim.keymap.set("n", lhs, "<cmd>RustLsp " .. cmd .. "<cr>", { buffer = buf, desc = desc })
      end
      map("<leader>cr", "runnables", "Run (cargo)")
      map("<leader>dr", "debuggables", "Debug (cargo)")
      map("<leader>ce", "expandMacro", "Expand macro")
      map("<leader>cc", "openCargo", "Open Cargo.toml")
      map("<leader>cx", "explainError", "Explain error")
    end,
  },
}
