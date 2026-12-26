-- G14 pilot session. The SwayFX config remains untouched.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto", scale = 1.5 })

hl.config({
    general = {
        gaps_in = 6,
        gaps_out = 14,
        border_size = 1,
        layout = "dwindle",
        col = {
            active_border = "rgba(99968fff)",
            inactive_border = "rgba(343330ff)",
        },
    },
    decoration = {
        rounding = 0,
        active_opacity = 1,
        inactive_opacity = 0.78,
        shadow = { enabled = false },
        blur = { enabled = false },
    },
    animations = { enabled = false },
    -- Keep the display in SDR when an app enters fullscreen.
    render = { cm_auto_hdr = 0 },
    input = {
        kb_layout = "us",
        kb_variant = "intl",
        repeat_delay = 300,
        repeat_rate = 50,
        follow_mouse = 1,
        mouse_refocus = true,
        touchpad = { natural_scroll = true, tap_to_click = true },
    },
    group = { auto_group = false },
    dwindle = { preserve_split = true },
    misc = { disable_hyprland_logo = true, force_default_wallpaper = 0 },
})

-- Shared desktop palette, managed by folio-theme.
dofile((os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")) .. "/hypr/g14/theme.lua")

-- Kitty may request maximization at startup. Keep it in the tiled layout.
hl.window_rule({ match = { class = "kitty" }, tile = true, suppress_event = "maximize" })

-- Place only the main Shiftray panel below the Folio status area.
hl.window_rule({
    match = { class = "shiftray", initial_title = "Shiftray" },
    float = true,
    move = { "monitor_w-window_w-18", 50 },
})

hl.on("hyprland.start", function()
    hl.exec_cmd("bash " .. os.getenv("HOME") .. "/.config/hypr/g14/start.sh")
end)

local function cmd(command)
    return hl.dsp.exec_cmd(command)
end
local home = os.getenv("HOME")
local menu = home .. "/.local/bin/desktop-menu-hypr"
hl.bind("SUPER + CTRL + T", cmd(home .. "/.local/bin/folio-theme menu"))

hl.bind("SUPER + Q", hl.dsp.window.close())
local codex_panel = dofile(home .. "/.config/hypr/g14/codex-workspace.lua")
hl.bind("SUPER + Return", codex_panel.open_terminal)
hl.gesture({ fingers = 3, direction = "up", action = codex_panel.show })
hl.gesture({ fingers = 3, direction = "down", action = codex_panel.hide })

hl.bind("SUPER + Space", cmd(menu .. " launcher"))
hl.bind("SUPER + Tab", cmd(menu .. " launcher"))
hl.bind("SUPER + W", cmd("helium-browser"))
hl.bind("SUPER + SHIFT + F", cmd("helium-browser"))
hl.bind("SUPER + E", cmd("xdg-open \"$HOME\""))
if hl.plugin and hl.plugin.hymission then
    hl.config({ plugin = { hymission = { workspace_strip_force_show = 1 } } })
    hl.bind("SUPER + T", function()
        hl.plugin.hymission.toggle("forceall")
    end)
end
hl.bind("CTRL + Q", hl.dsp.window.close())
hl.bind("SUPER + F", codex_panel.outside(hl.dsp.window.fullscreen()))
hl.bind("SUPER + ALT + F", codex_panel.outside(hl.dsp.window.fullscreen({ mode = "maximized" })))
hl.bind("SUPER + ALT + Space", codex_panel.outside(hl.dsp.window.float()))
hl.bind("SUPER + SHIFT + Space", codex_panel.outside(hl.dsp.window.float()))
hl.bind("SUPER + C", codex_panel.outside(hl.dsp.window.center()))
hl.bind("SUPER + B", hl.dsp.layout("preselect r"))
hl.bind("SUPER + V", hl.dsp.layout("preselect d"))
hl.bind("SUPER + Minus", hl.dsp.workspace.toggle_special("scratchpad"))
hl.bind("SUPER + SHIFT + Minus", hl.dsp.window.move({ workspace = "special:scratchpad" }))
hl.bind("SUPER + L", cmd(menu .. " lock"))
hl.bind("SUPER + ALT + L", cmd(menu .. " lock"), { locked = true })
hl.bind("SUPER + Escape", cmd(menu .. " lock"))
hl.bind("CTRL + ALT + Delete", cmd("qs ipc -c folio-hypr call folioPower toggle"))
hl.bind("CTRL + SUPER + R", cmd("hyprctl reload"))
hl.bind("SUPER + SHIFT + C", cmd("hyprctl reload"))
hl.bind("SUPER + S", hl.dsp.global("glyph-shot:shot"))
hl.bind("Print", hl.dsp.global("glyph-shot:shot"))
hl.bind("SUPER + SHIFT + S", hl.dsp.global("glyph-shot:shot"))
hl.bind("SUPER + SHIFT + V", cmd(menu .. " clipboard"))
hl.bind("SUPER + ALT + C", cmd("hyprpicker -a"))
hl.bind("SUPER + grave", cmd(menu .. " view next"))
hl.bind("SUPER + SHIFT + grave", cmd(menu .. " view prev"))
hl.bind("SUPER + slash", cmd(menu .. " keys"))
hl.bind("CTRL + SHIFT + Space", cmd("1password --quick-access"))
hl.bind("XF86Launch1", cmd("bash " .. home .. "/.config/sway/conf.d/tecla-shiftray-g14.sh toggle"))
hl.bind("XF86AudioRaiseVolume", cmd("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"), { repeating = true })
hl.bind("XF86AudioLowerVolume", cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { repeating = true })
hl.bind("XF86AudioMute", cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"))
hl.bind("XF86AudioMicMute", cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"))
hl.bind("XF86AudioPlay", cmd("playerctl play-pause"))
hl.bind("XF86AudioNext", cmd("playerctl next"))
hl.bind("XF86AudioPrev", cmd("playerctl previous"))
hl.bind("XF86AudioStop", cmd("playerctl stop"))
hl.bind("XF86MonBrightnessUp", cmd("brightnessctl -d amdgpu_bl1 set 5%+"), { repeating = true })
hl.bind("XF86MonBrightnessDown", cmd("brightnessctl -d amdgpu_bl1 set 5%-"), { repeating = true })
hl.bind("XF86KbdBrightnessDown", cmd("bash " .. home .. "/.config/sway/conf.d/brilho-teclado-g14.sh down"))
hl.bind("XF86KbdBrightnessUp", cmd("bash " .. home .. "/.config/sway/conf.d/brilho-teclado-g14.sh up"))
hl.bind("XF86Launch3", cmd("asusctl aura effect --next-mode"))
hl.bind("SUPER + SHIFT + L", cmd("systemctl suspend"))

for i = 1, 10 do
    local key = tostring(i % 10)
    hl.bind("SUPER + " .. key, hl.dsp.focus({ workspace = tostring(i) }))
    hl.bind("SUPER + SHIFT + " .. key, hl.dsp.window.move({ workspace = tostring(i), follow = true }))
    hl.bind("SUPER + ALT + " .. key, hl.dsp.window.move({ workspace = tostring(i) }))
end
hl.bind("CTRL + SUPER + Left", hl.dsp.focus({ workspace = "-1" }), { repeating = true })
hl.bind("CTRL + SUPER + Right", hl.dsp.focus({ workspace = "+1" }), { repeating = true })
hl.bind("SUPER + Page_Up", hl.dsp.focus({ workspace = "-1" }), { repeating = true })
hl.bind("SUPER + Page_Down", hl.dsp.focus({ workspace = "+1" }), { repeating = true })
for key, direction in pairs({ H = "left", J = "down", K = "up", L = "right" }) do
    hl.bind("SUPER + " .. key, hl.dsp.focus({ direction = direction }))
    hl.bind("SUPER + SHIFT + " .. key, hl.dsp.window.move({ direction = direction }))
end
hl.bind("SUPER + R", hl.dsp.submap("resize"))
hl.define_submap("resize", function()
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
hl.bind("ALT + SHIFT + H", cmd("wtype -M alt -M shift -k Left -m shift -m alt"))
hl.bind("ALT + SHIFT + J", cmd("wtype -M ctrl -k Tab -m ctrl"))
hl.bind("ALT + SHIFT + K", cmd("wtype -M ctrl -M shift -k Tab -m shift -m ctrl"))
hl.bind("ALT + SHIFT + L", cmd("wtype -M alt -M shift -k Right -m shift -m alt"))
hl.bind("SUPER + mouse:272", codex_panel.outside(hl.dsp.window.drag()), { mouse = true })
hl.bind("SUPER + mouse:273", codex_panel.outside(hl.dsp.window.resize()), { mouse = true })
hl.bind("SUPER + Z", codex_panel.outside(hl.dsp.window.drag()), { mouse = true })
hl.bind("SUPER + X", codex_panel.outside(hl.dsp.window.resize()), { mouse = true })

-- Manual grouping, matching the G14's former swayr shortcut.
hl.bind("SUPER + G", function()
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
hl.bind("SUPER + Comma", hl.dsp.group.toggle())
hl.bind("SUPER + U", hl.dsp.window.move({ out_of_group = true }))
hl.bind("ALT + Tab", function()
    local focused = hl.get_active_window()
    if focused and focused.group and focused.group.size > 1 then
        hl.dispatch(hl.dsp.group.next())
    else
        hl.dispatch(hl.dsp.window.cycle_next())
    end
end, { repeating = true })
hl.bind("SHIFT + ALT + Tab", hl.dsp.group.prev(), { repeating = true })
