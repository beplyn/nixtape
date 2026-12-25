-- rocks-treesitter installs parsers and highlights; nvim-treesitter adds indentexpr and
-- queries for the bundled parsers (c, lua, markdown), last so rock queries win.
local init = vim.api.nvim_get_runtime_file("lua/nvim-treesitter/init.lua", false)[1]
if init then
  vim.opt.runtimepath:append(vim.fs.joinpath(vim.fs.dirname(init), "..", "..", "runtime"))
end

-- a query that doesn't fit its parser throws on every file of that language; such files
-- fall back to Vim syntax, and lua/check.lua (run by rebuild) names the language.
local start = vim.treesitter.start
---@diagnostic disable-next-line: duplicate-set-field
vim.treesitter.start = function(bufnr, lang)
  bufnr = (bufnr == nil or bufnr == 0) and vim.api.nvim_get_current_buf() or bufnr
  if not pcall(start, bufnr, lang) then
    pcall(vim.treesitter.stop, bufnr)
    vim.bo[bufnr].syntax = vim.bo[bufnr].filetype
  end
end

vim.api.nvim_create_autocmd("FileType", {
  desc = "Treesitter indentation",
  callback = function(args)
    local lang = vim.treesitter.language.get_lang(vim.bo[args.buf].filetype)
    if not lang or not pcall(vim.treesitter.language.add, lang) then
      return
    end
    local ok, query = pcall(vim.treesitter.query.get, lang, "indents")
    if ok and query then
      vim.bo[args.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    end
  end,
})
