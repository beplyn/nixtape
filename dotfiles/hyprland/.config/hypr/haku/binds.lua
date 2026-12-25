-- Binds from binds.nix: each names an hl.dsp dispatcher path or a function below,
-- with its argument.
local binds = require("haku.data.binds")
local hs = require("hyprsplit")

local haku = {}

local dispatcher

local function address(w)
    return w and w.address
end

-- per-workspace layout (Mod+T); look.lua's until switched
local function layout()
    local ws = hl.get_active_workspace()
    return ws and ws.tiled_layout or hl.get_config("general.layout")
end

local function scrolling()
    return layout() == "scrolling"
end

-- Mod+Tab: hyprtasking's grid of this monitor's workspaces (plugins.lua)
function haku.overview()
    return function()
        hl.plugin.hyprtasking.toggle("cursor")
    end
end

-- a scrolling layout message (dwindle errors on it); there the tiling { dsp, arg }
function haku.scrolling(b)
    local tiling = b.tiling and dispatcher(b.tiling.dsp, b.tiling.arg)
    return function()
        if scrolling() then
            hl.dispatch(hl.dsp.layout(b.msg))
        elseif tiling then
            hl.dispatch(tiling)
        end
    end
end

-- scrolling's column widths (settings.nix); in dwindle the window cycles the same
-- fractions of the screen
local widths = { 1 / 3, 1 / 2, 2 / 3 }
function haku.cycle_width()
    return function()
        if scrolling() then
            hl.dispatch(hl.dsp.layout("colresize +conf"))
            return
        end
        local w = hl.get_active_window()
        if not w then
            return
        end
        local m = hl.get_active_monitor()
        local screen = m.width / m.scale
        local current = w.size.x / screen
        -- first one wider than this, else the narrowest
        local target = widths[1]
        for _, f in ipairs(widths) do
            if f > current + 0.02 then
                target = f
                break
            end
        end
        hl.dispatch(hl.dsp.window.resize({
            x = math.floor(target * screen) - w.size.x,
            y = 0,
            relative = true,
        }))
    end
end

-- next layout for the focused workspace; a reload resets to look.lua's
function haku.cycle_layout(layouts)
    return function()
        local ws = hl.get_active_workspace()
        if not ws then
            return
        end
        local current = layout()
        local next = layouts[1]
        for i, name in ipairs(layouts) do
            if name == current then
                next = layouts[i % #layouts + 1]
            end
        end
        hl.workspace_rule({ workspace = tostring(ws.id), layout = next })
    end
end

-- column_width per workspace id from Mod+T's picker (haku_column_width); no workspace
-- rule takes it, so windows opening there get their column resized
local column_widths = {}
function haku_column_width(id, width)
    column_widths[id] = width
end
hl.on("window.open", function(w)
    local ws = w and w.workspace
    local width = ws and ws.id and column_widths[ws.id]
    if not width or w.floating or ws.tiled_layout ~= "scrolling" then
        return
    end
    if address(hl.get_active_window()) == w.address then
        hl.dispatch(hl.dsp.layout("colresize " .. width))
    end
end)

-- w's column top to bottom; just w outside scrolling
local function column(w)
    local l = w.layout
    if scrolling() and type(l) == "table" and l.column then
        return l.column.windows
    end
    return { w }
end

-- niri's focus-window-or-workspace: along the column, then to the workspace beyond
function haku.focus_or_workspace(direction)
    local workspace = hs.dsp.focus({ workspace = direction == "down" and "+1" or "-1" })
    return function()
        local before = address(hl.get_active_window())
        hl.dispatch(hl.dsp.focus({ direction = direction }))
        if address(hl.get_active_window()) == before then
            workspace()
        end
    end
end

-- niri's move-column-left/right: swap columns; the window alone in tiling
function haku.move_column(direction)
    return function()
        if scrolling() then
            hl.dispatch(hl.dsp.layout("swapcol " .. direction:sub(1, 1)))
        else
            hl.dispatch(hl.dsp.window.move({ direction = direction }))
        end
    end
end

-- focused column to { workspace = n } or { offset = ±1 }; focus follows
function haku.move_column_to_workspace(target)
    return function()
        local focused = hl.get_active_window()
        if not focused then
            return
        end
        local workspace = tonumber(hs.get_workspace_string(
            target.workspace and tostring(target.workspace) or string.format("%+d", target.offset)
        ))
        if workspace < 1 or workspace == focused.workspace.id then
            return
        end
        local windows = column(focused)
        for _, w in ipairs(windows) do
            hl.dispatch(hl.dsp.window.move({
                workspace = workspace,
                follow = false,
                window = "address:" .. w.address,
            }))
        end
        hl.dispatch(hl.dsp.focus({ workspace = workspace }))
        -- they land as separate columns: stack each onto the one before
        for i = 2, #windows do
            hl.dispatch(hl.dsp.focus({ window = "address:" .. windows[i].address }))
            hl.dispatch(hl.dsp.layout("consume_or_expel prev"))
        end
        hl.dispatch(hl.dsp.focus({ window = "address:" .. focused.address }))
    end
end

-- focused window to the workspace ±1 on this monitor; focus follows
function haku.move_window_to_workspace(offset)
    return function()
        local focused = hl.get_active_window()
        if not focused then
            return
        end
        local workspace = tonumber(hs.get_workspace_string(string.format("%+d", offset)))
        if workspace < 1 or workspace == focused.workspace.id then
            return
        end
        hl.dispatch(hl.dsp.window.move({
            workspace = workspace,
            follow = true,
            window = "address:" .. focused.address,
        }))
    end
end

-- focused window to the monitor at "l", "r", "u" or "d"
function haku.move_window_to_monitor(direction)
    return function()
        hl.dispatch(hl.dsp.window.move({ monitor = direction }))
    end
end

-- hyprsunset at this temperature, or off
local night = false
function haku.night_light(temperature)
    return function()
        night = not night
        hl.exec_cmd(night and ("hyprctl hyprsunset temperature " .. temperature) or "hyprctl hyprsunset temperature 6000")
    end
end

-- "haku.x" from above, "split.x" from hs.dsp, else hl.dsp
function dispatcher(path, arg)
    local custom = path:match("^haku%.(.+)$")
    if custom then
        return haku[custom](arg)
    end
    local fn = hl.dsp
    local split = path:match("^split%.(.+)$")
    if split then
        fn, path = hs.dsp, split
    end
    for part in path:gmatch("[^.]+") do
        fn = fn[part]
    end
    return fn(arg)
end

for _, b in ipairs(binds) do
    hl.bind(b.key, dispatcher(b.dsp, b.arg), b.opts)
end

-- Mod+drag moves, Mod+right-drag resizes
hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Mod+scroll through workspaces, Mod+Shift+scroll through columns
hl.bind("SUPER + mouse_down", hs.dsp.focus({ workspace = "+1" }))
hl.bind("SUPER + mouse_up", hs.dsp.focus({ workspace = "-1" }))
hl.bind("SUPER + SHIFT + mouse_down", hl.dsp.layout("move +col"))
hl.bind("SUPER + SHIFT + mouse_up", hl.dsp.layout("move -col"))

-- off with hyprtasking (plugins.nix)
--[[
-- Escape closes the overview, and still reaches the window otherwise
hl.bind("Escape", function()
    if hl.plugin.hyprtasking.is_active() then
        hl.plugin.hyprtasking.toggle("all")
    end
end, { non_consuming = true })
]]

return haku
