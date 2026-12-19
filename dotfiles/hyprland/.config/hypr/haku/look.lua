-- layout, decoration, animations; sizes from settings.nix, Material 3 curves
local t = require("haku.data.theme")

-- "1d2021" -> "rgb(1d2021)"; focused gets the accents as a gradient
local function rgb(hex)
    return "rgb(" .. hex .. ")"
end
local focused = {}
for i, c in ipairs(t.border_colors) do
    focused[i] = rgb(c)
end

hl.config({
    general = {
        -- tiling; niri's columns (scrolling) on Mod+T
        layout = "dwindle",
        gaps_in = t.window_gaps,
        gaps_out = t.gaps,
        gaps_workspaces = 50,
        border_size = t.border,
        col = {
            active_border = { colors = focused, angle = 45 },
            inactive_border = rgb(t.inactive_border),
        },
        resize_on_border = true,
        -- no wrapping at column ends; Mod+J/K go on to the next workspace
        no_focus_fallback = true,
        snap = {
            enabled = true,
            window_gap = t.window_gaps,
            monitor_gap = t.gaps,
            respect_gaps = true,
        },
    },

    -- the scrolling layout on Mod+T
    scrolling = {
        column_width = t.column_width,
        explicit_column_widths = t.column_widths,
        -- center-focused-column "never": scroll just far enough
        focus_fit_method = 1,
        follow_focus = true,
    },

    -- the tiling layout on Mod+T
    dwindle = {
        preserve_split = true,
        smart_resizing = true,
    },

    decoration = {
        rounding = t.radius,
        -- squircle corners
        rounding_power = 2.5,
        -- frosted glass behind the translucent shell and windows
        blur = {
            enabled = true,
            size = t.blur_size,
            passes = t.blur_passes,
            noise = 0.02,
            vibrancy = 0.2,
            new_optimizations = true,
            popups = true,
        },
        -- niri's: soft, 4px down
        shadow = {
            enabled = true,
            range = t.shadow_range,
            render_power = 3,
            offset = { 0, 4 },
        },
        -- the scratchpad dims what is under it
        dim_special = 0.3,
    },

    animations = {
        enabled = true,
    },

    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        force_default_wallpaper = 0,
        focus_on_activate = true,
        animate_manual_resizes = true,
        mouse_move_enables_dpms = true,
        -- the pointer on an empty monitor focuses it, so what opens next opens there
        -- (follow_mouse already moves focus onto windows; a game that grabs the pointer keeps it)
        mouse_move_focuses_monitor = true,
        key_press_enables_dpms = true,
        -- if the locker dies (quickshell's lock), the session stays locked and a new
        -- locker can take over: from a TTY, hyprctl --instance 0 dispatch 'hl.dsp.exec_cmd("hyprlock")'
        allow_session_lock_restore = true,
    },

    ecosystem = {
        no_update_news = true,
        no_donation_nag = true,
    },

    -- XWayland apps unscaled rather than blurry
    xwayland = {
        force_zero_scaling = true,
    },
})

hl.curve("emphasizedDecel", { type = "bezier", points = { { 0.05, 0.7 }, { 0.1, 1 } } })
hl.curve("emphasizedAccel", { type = "bezier", points = { { 0.3, 0 }, { 0.8, 0.15 } } })
hl.curve("standard", { type = "bezier", points = { { 0.2, 0 }, { 0, 1 } } })
hl.curve("menuDecel", { type = "bezier", points = { { 0.1, 1 }, { 0, 1 } } })
-- a slight overshoot for moving windows
hl.curve("expressiveSpatial", { type = "bezier", points = { { 0.38, 1.21 }, { 0.22, 1 } } })

hl.animation({ leaf = "windowsIn", enabled = true, speed = 4, bezier = "emphasizedDecel", style = "popin 80%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2.5, bezier = "emphasizedAccel", style = "popin 90%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 4, bezier = "expressiveSpatial", style = "slide" })
hl.animation({ leaf = "border", enabled = true, speed = 6, bezier = "standard" })
hl.animation({ leaf = "fade", enabled = true, speed = 3, bezier = "standard" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 3, bezier = "menuDecel", style = "slide" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 2, bezier = "emphasizedAccel", style = "slide" })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 2, bezier = "menuDecel" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 2, bezier = "emphasizedAccel" })
-- niri's workspaces stack vertically
hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "emphasizedDecel", style = "slidevert" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 4, bezier = "emphasizedDecel", style = "slidefadevert 15%" })
hl.animation({ leaf = "zoomFactor", enabled = true, speed = 7, bezier = "standard" })

-- frosted shell: the bar and quickshell's panels blur what is
-- behind them; ignore_alpha keeps their clear margins sharp
hl.layer_rule({
    name = "frosted-shell",
    match = { namespace = "^haku-.*$" },
    blur = true,
    ignore_alpha = 0.3,
})

-- pickers and region selection appear at once
hl.layer_rule({
    name = "instant-pickers",
    match = { namespace = "^(hyprpicker|selection)$" },
    no_anim = true,
})

-- full-screen shell layers animate their own contents; a layer slide
-- would drag the whole screen in under them
hl.layer_rule({
    name = "fullscreen-shell",
    match = { namespace = "^(haku-overview|haku-wallpapers|haku-shot|haku-polkit|haku-close|haku-layouts|haku-wallswitch|hakuwall)$" },
    no_anim = true,
})
