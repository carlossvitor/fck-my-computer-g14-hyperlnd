-- BEGIN FOLIO OMARCHY
-- Omarchy uses Win+T for floating windows; this replaces it with Hymission.
hl.config({ plugin = { hymission = { workspace_strip_force_show = 1 } } })
o.rebind("SUPER + T", "Visão geral Folio", function()
  if hl.plugin and hl.plugin.hymission then
    hl.plugin.hymission.toggle("forceall")
  end
end)

-- Glyph's own global shortcut opens its screenshot selector.
o.rebind("Print", "Captura Glyph", hl.dsp.global("glyph-shot:shot"))
o.rebind("SUPER + S", "Captura Glyph", hl.dsp.global("glyph-shot:shot"))
o.rebind("SUPER + SHIFT + S", "Captura Glyph", hl.dsp.global("glyph-shot:shot"))
-- END FOLIO OMARCHY
