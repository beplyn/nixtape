-- `nvim file` in a terminal opens it in the previous window; git commit (and rebase)
-- waits until the message buffer closes
require("flatten").setup({
  window = { open = "alternate" },
})
