-- A hidden workspace with tiled apps and floating dialogs.
local panel = {}
local workspace = "special:codex"
local single_codex_width = 0.7

function panel.contains(window)
    return window and window.workspace and window.workspace.addressable_name == workspace
end

function panel.focused()
    return panel.contains(hl.get_active_window())
end

hl.layout.register("codex-half", {
    recalculate = function(ctx)
        local count = #ctx.targets
        if count == 0 then return end
        local first = ctx.targets[1].window
        local monitor = first and first.monitor or hl.get_active_monitor()
        if not monitor then return end
        -- The panel starts at the monitor edge, above the bar's reserved space.
        local top = monitor.y
        local height = math.max(1, math.floor(monitor.mode.height / 2))
        if count == 1 and first and first.class == "codex-scratchpad" then
            local width = math.floor(ctx.area.w * single_codex_width)
            ctx.targets[1]:place({
                x = ctx.area.x + math.floor((ctx.area.w - width) / 2),
                y = top, w = width, h = height,
            })
            return
        end
        for index, target in ipairs(ctx.targets) do
            local left = ctx.area.x + math.floor(ctx.area.w * (index - 1) / count)
            local right = ctx.area.x + math.floor(ctx.area.w * index / count)
            target:place({ x = left, y = top, w = right - left, h = height })
        end
    end,
})

hl.window_rule({
    match = { class = "^codex-scratchpad$" },
    workspace = workspace .. " silent",
    tile = true,
    suppress_event = "maximize fullscreen",
})
hl.window_rule({
    match = { workspace = workspace },
    tile = true,
    border_size = 0,
    rounding = 0,
    opacity = "1 override 1 override",
    suppress_event = "maximize fullscreen",
    no_xdg_drags = true,
})
hl.workspace_rule({
    workspace = workspace,
    layout = "lua:codex-half",
    gaps_in = 0,
    gaps_out = 0,
    on_created_empty = 'kitty --class codex-scratchpad --title Codex --directory "$HOME" codex',
})

-- Also migrate the running Codex session when the config is reloaded.
local normalizing = false
local function tile_window(window)
    if normalizing or not panel.contains(window) or not window.mapped then return end
    local tags = window.tags
    if type(tags) == "table" then
        for _, tag in pairs(tags) do
            if type(tag) == "string" and tag:match("^folio%-dialog%*?$") then return end
        end
    elseif type(tags) == "string" and tags:find("folio-dialog", 1, true) then
        return
    end
    normalizing = true
    local ok, err = pcall(function()
        local target = "address:" .. window.address
        if (window.fullscreen or 0) ~= 0 or (window.fullscreen_client or 0) ~= 0 then
            hl.dispatch(hl.dsp.window.fullscreen_state({
                window = target, internal = 0, client = 0, action = "set", layout_aware = false,
            }))
        end
        if window.floating then
            hl.dispatch(hl.dsp.window.float({ window = target, action = "disable" }))
        end
    end)
    normalizing = false
    if not ok then error(err) end
end
local function tile_workspace()
    for _, window in ipairs(hl.get_workspace_windows(workspace)) do
        tile_window(window)
    end
end
hl.on("window.open", tile_window)
hl.on("window.move_to_workspace", tile_window)
hl.on("window.update_state", tile_window)
hl.on("window.fullscreen", tile_window)
hl.on("config.reloaded", tile_workspace)

function panel.show()
    local monitor = hl.get_active_monitor()
    if not monitor then return end
    monitor:set_special_workspace("codex")
    tile_workspace()
end

function panel.hide()
    local monitor = hl.get_active_monitor()
    local active = monitor and monitor.active_special_workspace
    if active and active.addressable_name == workspace then
        monitor:set_special_workspace(nil)
    end
end

function panel.open_terminal()
    if panel.focused() then
        hl.exec_cmd("kitty", { workspace = workspace, tile = true, suppress_event = "maximize fullscreen" })
    else
        hl.exec_cmd("kitty")
    end
end

-- Free movement and fullscreen remain available outside this workspace.
function panel.outside(dispatcher)
    return function()
        if not panel.focused() then
            return hl.dispatch(dispatcher)
        end
    end
end

return panel
