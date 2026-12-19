-- `nvim file` in a terminal opens the file in the window you were in before it; git commit
-- (and rebase) waits until you close the message's buffer, as with a normal editor
require("flatten").setup({
  window = { open = "alternate" },
})
