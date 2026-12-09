-- BEGIN FOLIO OMARCHY
hl.config({
  general = { gaps_in = 6, gaps_out = 14, border_size = 1 },
  decoration = {
    rounding = 0,
    active_opacity = 1,
    inactive_opacity = 0.78,
    shadow = { enabled = false },
    blur = { enabled = false },
  },
  input = { follow_mouse = 1, mouse_refocus = true },
})
hl.window_rule({
  match = { class = "shiftray", initial_title = "Shiftray" },
  float = true,
  move = { "monitor_w-window_w-18", 50 },
})
-- END FOLIO OMARCHY
