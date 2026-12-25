-- rustaceanvim runs rust-analyzer (from Nix), also for lone .rs files; debugs via
-- lldb-dap and gives neotest its Rust adapter.
vim.g.rustaceanvim = {
  server = {
    capabilities = require("blink.cmp").get_lsp_capabilities(),
    -- no pop-ups for rust-analyzer's status ("Failed to discover workspace" on lone files);
    -- project problems still come as diagnostics
    status_notify_level = false,
    -- a lone file has no cargo project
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
