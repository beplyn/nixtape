require("neotest").setup({
  adapters = {
    require("neotest-gtest"),
    require("neotest-golang"),
    require("neotest-haskell"),
    require("rustaceanvim.neotest"),
    require("neotest-zig"),
  },
})
