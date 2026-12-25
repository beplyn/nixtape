-- The language servers, all from Nix (on PATH). rust-analyzer is rustaceanvim's. nvim-lspconfig supplies each one's
-- defaults; vim.lsp.config adds ours on top.
local host = require("host")

-- every server: what blink.cmp can complete
vim.lsp.config("*", {
  capabilities = require("blink.cmp").get_lsp_capabilities(),
})

-- nixd: options from this flake and host
local flake = '(builtins.getFlake "/etc/nixos")'
vim.lsp.config("nixd", {
  settings = {
    nixd = {
      nixpkgs = { expr = ("import %s.inputs.nixpkgs { }"):format(flake) },
      options = {
        nixos = { expr = ('%s.nixosConfigurations."%s-%s".options'):format(flake, host.name, host.theme) },
      },
    },
  },
})

-- clangd: asks Nix's compilers (any in the store) for their include paths, runs the project's
-- .clang-tidy, indexes the whole project, and leaves #include lines to you
vim.lsp.config("clangd", {
  cmd = {
    "clangd",
    "--query-driver=/nix/store/*/bin/*",
    "--clang-tidy",
    "--background-index",
    "--header-insertion=never",
    "--completion-style=detailed",
  },
})

-- lua_ls: Neovim's API, libuv's and the plugins' (Snacks, …), for this config; formatting is
-- off (lua/plugins/conform.lua)
vim.lsp.config("lua_ls", {
  settings = {
    Lua = {
      runtime = { version = "LuaJIT" },
      workspace = {
        checkThirdParty = false,
        library = {
          vim.env.VIMRUNTIME,
          "${3rd}/luv/library",
          vim.fs.joinpath(vim.fn.stdpath("data"), "rocks", "share", "lua", "5.1"),
        },
      },
      format = { enable = false },
    },
  },
})

-- csharp-ls crashes on a lone .cs file: it starts only below a .sln, .slnx or .csproj
vim.lsp.config("csharp_ls", { workspace_required = true })

-- jdtls: java-debug (NVIM_JAVA_DEBUG, packages/nvim.nix) as a bundle, for nvim-jdtls's debugging
vim.lsp.config("jdtls", {
  init_options = { bundles = vim.env.NVIM_JAVA_DEBUG and { vim.env.NVIM_JAVA_DEBUG } or {} },
})

local servers = {
  "clangd",
  "hls",
  "zls",
  "fish_lsp",
  "bashls",
  "csharp_ls",
  "gopls",
  -- golangci-lint's findings as diagnostics; it reads a project's .golangci.yml
  "golangci_lint_ls",
  "jdtls",
  "kotlin_language_server",
  "marksman",
  "nixd",
  "lua_ls",
  "neocmake",
  "qmlls",
}

vim.lsp.enable(servers)

-- lspconfig lists filetypes Neovim doesn't have (c.doxygen, gotmpl, markdown.mdx, qmljs); they
-- never match, and checkhealth warns about each. After start-up: lspconfig's lsp/*.lua isn't
-- on the runtimepath yet while this file runs
vim.api.nvim_create_autocmd("VimEnter", {
  once = true,
  callback = function()
    -- checkhealth's own list (vim.filetype has no public one)
    local ok, known = pcall(vim.filetype._get_known_filetypes)
    if not ok or type(known) ~= "table" then
      known = {}
      for _, ft in ipairs(vim.fn.getcompletion("", "filetype")) do
        known[ft] = true
      end
    end
    for _, name in ipairs(servers) do
      local config = vim.lsp.config[name]
      if config and config.filetypes then
        config.filetypes = vim.tbl_filter(function(ft)
          return known[ft]
        end, config.filetypes)
        vim.lsp.config[name] = config
      end
    end
  end,
})

-- FIM completions from local Ollama via lsp-ai, shown by blink.cmp. NixOS sets
-- these where services.llm is on (modules/nixos/services/llm.nix).
local model, port = vim.env.NVIM_LSP_AI_MODEL, vim.env.NVIM_OLLAMA_PORT
if model and port then
  vim.lsp.config("lsp_ai", {
    -- lspconfig ships an empty list
    filetypes = {
      "c", "cpp", "cs", "rust", "zig", "go", "java", "kotlin", "haskell", "nix", "lua", "python", "sh", "bash",
      "fish", "javascript", "typescript", "css", "html", "json", "toml", "yaml", "markdown",
    },
    init_options = {
      -- lsp-ai needs the key, even empty
      memory = { file_store = vim.empty_dict() },
      models = {
        ollama = {
          type = "ollama",
          model = model,
          generate_endpoint = ("http://127.0.0.1:%s/api/generate"):format(port),
          max_requests_per_second = 4,
        },
      },
      completion = {
        model = "ollama",
        parameters = {
          max_context = 2048,
          -- qwen2.5-coder fim tokens
          fim = {
            start = "<|fim_prefix|>",
            middle = "<|fim_suffix|>",
            ["end"] = "<|fim_middle|>",
          },
          options = {
            num_predict = 48,
            -- not the 64k server default: keeps it small next to the agent model
            num_ctx = 4096,
            temperature = 0.2,
          },
          keep_alive = "30m",
        },
      },
    },
  })
  vim.lsp.enable("lsp_ai")
end
