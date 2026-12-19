require("gitsigns").setup({
  signs = {
    add = { text = "│" },
    change = { text = "│" },
    delete = { text = "_" },
    topdelete = { text = "^" },
    changedelete = { text = "~" },
  },
  current_line_blame = false,
  numhl = true,
  linehl = false,
  word_diff = false,
  on_attach = function(buf)
    local gs = require("gitsigns")
    local function map(lhs, rhs, desc)
      vim.keymap.set("n", lhs, rhs, { buffer = buf, desc = desc })
    end
    map("]h", function() gs.nav_hunk("next") end, "Next change")
    map("[h", function() gs.nav_hunk("prev") end, "Previous change")
    map("<leader>gs", gs.stage_hunk, "Stage change")
    map("<leader>gr", gs.reset_hunk, "Reset change")
    map("<leader>gp", gs.preview_hunk, "Preview change")
    map("<leader>gb", function() gs.blame_line({ full = true }) end, "Blame line")
  end,
})
