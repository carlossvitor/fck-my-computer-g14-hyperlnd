-- BEGIN FOLIO OMARCHY
hl.on("hyprland.start", function()
  hl.exec_cmd("bash " .. os.getenv("HOME") .. "/.config/omarchy/folio/start.sh")
end)
-- END FOLIO OMARCHY
