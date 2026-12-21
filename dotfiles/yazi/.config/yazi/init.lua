require("full-border"):setup()
require("git"):setup({
  ["order"] = 1500
})
require("starship"):setup()
require("relative-motions"):setup({ show_numbers = "relative_absolute", show_motion = true })
-- '' jumps back to the last folder, like vim
require("bookmarks"):setup({
  last_directory = { enable = true, persist = false, mode = "dir" },
  persist = "all",
})
