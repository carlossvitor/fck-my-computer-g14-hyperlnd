-- BEGIN FOLIO OMARCHY
-- Personal G14 bindings replace Omarchy defaults. The theme selector
-- (SUPER + CTRL + T) is kept so themes remain selectable.
local function bind(keys, dispatcher, options)
    o.rebind(keys, "Folio " .. keys, dispatcher, options)
end

local function cmd(command)
    return hl.dsp.exec_cmd(command)
end
local home = os.getenv("HOME")
local menu = "bash " .. home .. "/.config/omarchy/folio/menu.sh"

-- Omarchy binds several physical keycodes instead of key names. Unbind those
-- aliases too; otherwise both the Omarchy action and the Folio action run.
for i = 1, 10 do
    local code = "code:" .. tostring(i + 9)
    hl.unbind("SUPER + " .. code)
    hl.unbind("SUPER + SHIFT + " .. code)
    if i <= 5 then hl.unbind("SUPER + ALT + " .. code) end
end
hl.unbind("SUPER + code:20")          -- Minus: Omarchy resize vs Folio scratchpad
hl.unbind("SUPER + SHIFT + code:20")  -- Shift+Minus
hl.unbind("SUPER + code:49")          -- Grave: Omarchy console vs Folio view
hl.unbind("SUPER + SHIFT + code:49")  -- Shift+Grave
hl.unbind("SUPER + " .. require("default.hypr.keyboard").key("SLASH"))

bind("SUPER + Q", hl.dsp.window.close())
bind("SUPER + Return", hl.dsp.exec_cmd("kitty"))
bind("SUPER + Space", cmd("omarchy menu toggle root"))
bind("SUPER + Tab", cmd(menu .. " launcher"))
bind("SUPER + W", cmd("helium-browser"))
bind("SUPER + SHIFT + F", cmd("helium-browser"))
bind("SUPER + E", cmd("xdg-open \"$HOME\""))
if hl.plugin and hl.plugin.hymission then
    hl.config({ plugin = { hymission = { workspace_strip_force_show = 1 } } })
    bind("SUPER + T", function()
        hl.plugin.hymission.toggle("forceall")
    end)
end
bind("CTRL + Q", hl.dsp.window.close())
bind("SUPER + F", hl.dsp.window.fullscreen())
bind("SUPER + ALT + F", hl.dsp.window.fullscreen({ mode = "maximized" }))
bind("SUPER + ALT + Space", hl.dsp.window.float())
bind("SUPER + SHIFT + Space", hl.dsp.window.float())
bind("SUPER + C", hl.dsp.window.center())
bind("SUPER + B", hl.dsp.layout("preselect r"))
bind("SUPER + V", hl.dsp.layout("preselect d"))
bind("SUPER + Minus", hl.dsp.workspace.toggle_special("scratchpad"))
bind("SUPER + SHIFT + Minus", hl.dsp.window.move({ workspace = "special:scratchpad" }))
bind("SUPER + L", cmd(menu .. " lock"))
bind("SUPER + ALT + L", cmd(menu .. " lock"), { locked = true })
bind("SUPER + Escape", cmd(menu .. " lock"))
bind("CTRL + ALT + Delete", cmd(menu .. " power"))
bind("CTRL + SUPER + R", cmd("hyprctl reload"))
bind("SUPER + SHIFT + C", cmd("hyprctl reload"))
bind("SUPER + S", hl.dsp.global("glyph-shot:shot"))
bind("Print", hl.dsp.global("glyph-shot:shot"))
bind("SUPER + SHIFT + S", hl.dsp.global("glyph-shot:shot"))
bind("SUPER + SHIFT + V", cmd("omarchy-shell shell toggle omarchy.clipboard"))
bind("SUPER + ALT + C", cmd("hyprpicker -a"))
bind("SUPER + grave", cmd(menu .. " view next"))
bind("SUPER + SHIFT + grave", cmd(menu .. " view prev"))
bind("SUPER + slash", cmd(menu .. " keys"))
bind("CTRL + SHIFT + Space", cmd("1password --quick-access"))
bind("XF86Launch1", cmd("bash " .. home .. "/.config/sway/conf.d/tecla-shiftray-g14.sh toggle"))
bind("XF86AudioRaiseVolume", cmd("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"), { repeating = true })
bind("XF86AudioLowerVolume", cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { repeating = true })
bind("XF86AudioMute", cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"))
bind("XF86AudioMicMute", cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"))
bind("XF86AudioPlay", cmd("playerctl play-pause"))
bind("XF86AudioNext", cmd("playerctl next"))
bind("XF86AudioPrev", cmd("playerctl previous"))
bind("XF86AudioStop", cmd("playerctl stop"))
bind("XF86MonBrightnessUp", cmd("brightnessctl -d amdgpu_bl1 set 5%+"), { repeating = true })
bind("XF86MonBrightnessDown", cmd("brightnessctl -d amdgpu_bl1 set 5%-"), { repeating = true })
bind("XF86KbdBrightnessDown", cmd("bash " .. home .. "/.config/sway/conf.d/brilho-teclado-g14.sh down"))
bind("XF86KbdBrightnessUp", cmd("bash " .. home .. "/.config/sway/conf.d/brilho-teclado-g14.sh up"))
bind("XF86Launch3", cmd("asusctl aura effect --next-mode"))
bind("SUPER + SHIFT + L", cmd("systemctl suspend"))

for i = 1, 10 do
    local key = tostring(i % 10)
    bind("SUPER + " .. key, hl.dsp.focus({ workspace = tostring(i) }))
    bind("SUPER + SHIFT + " .. key, hl.dsp.window.move({ workspace = tostring(i), follow = true }))
    bind("SUPER + ALT + " .. key, hl.dsp.window.move({ workspace = tostring(i) }))
end
bind("CTRL + SUPER + Left", hl.dsp.focus({ workspace = "-1" }), { repeating = true })
bind("CTRL + SUPER + Right", hl.dsp.focus({ workspace = "+1" }), { repeating = true })
bind("SUPER + Page_Up", hl.dsp.focus({ workspace = "-1" }), { repeating = true })
bind("SUPER + Page_Down", hl.dsp.focus({ workspace = "+1" }), { repeating = true })
for key, direction in pairs({ H = "left", J = "down", K = "up", L = "right" }) do
    bind("SUPER + " .. key, hl.dsp.focus({ direction = direction }))
    bind("SUPER + SHIFT + " .. key, hl.dsp.window.move({ direction = direction }))
end
bind("SUPER + R", hl.dsp.submap("folio-resize"))
hl.define_submap("folio-resize", function()
    hl.bind("H", hl.dsp.window.resize({ x = -10, y = 0, relative = true }), { repeating = true })
    hl.bind("J", hl.dsp.window.resize({ x = 0, y = 10, relative = true }), { repeating = true })
    hl.bind("K", hl.dsp.window.resize({ x = 0, y = -10, relative = true }), { repeating = true })
    hl.bind("L", hl.dsp.window.resize({ x = 10, y = 0, relative = true }), { repeating = true })
    hl.bind("SHIFT + H", hl.dsp.window.resize({ x = -2, y = 0, relative = true }), { repeating = true })
    hl.bind("SHIFT + J", hl.dsp.window.resize({ x = 0, y = 2, relative = true }), { repeating = true })
    hl.bind("SHIFT + K", hl.dsp.window.resize({ x = 0, y = -2, relative = true }), { repeating = true })
    hl.bind("SHIFT + L", hl.dsp.window.resize({ x = 2, y = 0, relative = true }), { repeating = true })
    hl.bind("Return", hl.dsp.submap("reset"))
    hl.bind("Escape", hl.dsp.submap("reset"))
    hl.bind("SUPER + R", hl.dsp.submap("reset"))
end)
bind("ALT + SHIFT + H", cmd("wtype -M alt -M shift -k Left -m shift -m alt"))
bind("ALT + SHIFT + J", cmd("wtype -M ctrl -k Tab -m ctrl"))
bind("ALT + SHIFT + K", cmd("wtype -M ctrl -M shift -k Tab -m shift -m ctrl"))
bind("ALT + SHIFT + L", cmd("wtype -M alt -M shift -k Right -m shift -m alt"))
bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })
bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })
bind("SUPER + Z", hl.dsp.window.drag(), { mouse = true })
bind("SUPER + X", hl.dsp.window.resize(), { mouse = true })

-- Manual grouping, matching the G14's former swayr shortcut.
bind("SUPER + G", function()
    local focused = hl.get_active_window()
    if not focused or not focused.workspace or focused.floating or focused.fullscreen ~= 0 then return end
    local windows = hl.get_workspace_windows(focused.workspace)
    if #windows < 2 then return end
    local target = "address:" .. focused.address
    if not focused.group then
        hl.dispatch(hl.dsp.group.toggle({ window = target }))
        focused = hl.get_active_window()
    end
    local group = focused and focused.group
    if not group or group.locked or group.denied then return end
    for _, window in ipairs(windows) do
        if window.address ~= focused.address and not window.floating and window.fullscreen == 0
            and not (window.group and (window.group.locked or window.group.denied)) then
            group:add(window)
        end
    end
    hl.dispatch(hl.dsp.focus({ window = target }))
end)
bind("SUPER + Comma", hl.dsp.group.toggle())
bind("SUPER + U", hl.dsp.window.move({ out_of_group = true }))
bind("ALT + Tab", function()
    local focused = hl.get_active_window()
    if focused and focused.group and focused.group.size > 1 then
        hl.dispatch(hl.dsp.group.next())
    else
        hl.dispatch(hl.dsp.window.cycle_next())
    end
end, { repeating = true })
bind("SHIFT + ALT + Tab", hl.dsp.group.prev(), { repeating = true })

-- END FOLIO OMARCHY
