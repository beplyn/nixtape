-- rustaceanvim runs rust-analyzer (from Nix) itself, also for a lone .rs file with no
-- Cargo.toml. It debugs through lldb-dap and gives neotest its Rust adapter.
vim.g.rustaceanvim = {
  server = {
    capabilities = require("blink.cmp").get_lsp_capabilities(),
    -- no pop-ups for rust-analyzer's own status ("Failed to discover workspace" on a lone
    -- .rs file); problems in a project still come as diagnostics
    status_notify_level = false,
    -- a lone file has no cargo project to check
    settings = function(root, defaults)
      if not root then
        defaults["rust-analyzer"] = vim.tbl_deep_extend("force", defaults["rust-analyzer"] or {}, { checkOnSave = false })
      end
      return defaults
    end,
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
