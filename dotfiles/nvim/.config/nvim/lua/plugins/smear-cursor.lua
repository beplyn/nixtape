-- cursor glides with an accent smear; WezTerm draws the legacy computing block glyphs
-- itself, so its edges are smooth
require("smear_cursor").setup({
  cursor_color = require("host").accent,
  stiffness = 0.7,
  trailing_stiffness = 0.4,
  distance_stop_animating = 0.3,
  smear_between_buffers = true,
  smear_between_neighbor_lines = true,
  smear_insert_mode = true,
  legacy_computing_symbols_support = true,
})
