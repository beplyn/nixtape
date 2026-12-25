-- Braces on their own line wherever the formatter can do it: clang-format reads ~/.clang-format
-- (Allman; a project's own wins), rustfmt and shfmt are told. Go and Zig keep their tools'
-- style (the languages require it), and so does Kotlin (ktlint); Haskell and fish have no braces.
require("conform").setup({
  formatters_by_ft = {
    c = { "clang-format" },
    cpp = { "clang-format" },
    cs = { "clang-format" },
    java = { "clang-format" },
    javascript = { "clang-format" },
    typescript = { "clang-format" },
    rust = { "rustfmt" },
    sh = { "shfmt" },
    bash = { "shfmt" },
    fish = { "fish_indent" },
    kotlin = { "ktlint" },
  },
  formatters = {
    -- outside ~ (a USB stick, /tmp) no .clang-format is found above the file: use ~'s anyway
    ["clang-format"] = {
      prepend_args = function(_, ctx)
        local home = vim.fs.joinpath(vim.env.HOME, ".clang-format")
        if vim.fs.find(".clang-format", { upward = true, path = ctx.dirname })[1] or not vim.uv.fs_stat(home) then
          return {}
        end
        return { "--style=file:" .. home }
      end,
    },
    rustfmt = {
      -- nightly, from packages/nvim.nix: brace_style is unstable
      command = vim.env.NVIM_RUSTFMT or "rustfmt",
      prepend_args = { "--config", "brace_style=AlwaysNextLine,control_brace_style=AlwaysNextLine" },
    },
    shfmt = { prepend_args = { "-i", "2", "-fn" } },
  },
  -- no formatter puts Nix's braces or Lua's table braces on their own line: those stay as written
  format_on_save = function(bufnr)
    local skip = { nix = true, lua = true }
    if skip[vim.bo[bufnr].filetype] then
      return
    end
    return { lsp_format = "fallback", timeout_ms = 1000 }
  end,
})
