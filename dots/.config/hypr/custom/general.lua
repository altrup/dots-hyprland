hl.config({
    xwayland = {
        force_zero_scaling = true,
    },
    debug = {
        disable_scale_checks = true,
    },
    general = {
        -- Gaps and border
        gaps_in = 2.5,
    },
})

hl.gesture({
    fingers = 4,
    direction = "vertical",
    action = "special",
    workspace_name = "special",
})
hl.gesture({ fingers = 4, direction = "up", action = "unset" })
hl.gesture({ fingers = 4, direction = "down", action = "unset" })

-- 3-finger swipes drive shell panels instead of moving the window
hl.gesture({ fingers = 3, direction = "swipe", action = "unset" })

-- Finger-following swipes: horizontal drags the sidebars along
-- [right sidebar] <- none -> [left sidebar], vertical toggles the overview.
-- The shell's SwipeGesture service reads these events and moves the panels.
-- scale converts the gesture's delta to touchpad units, where 300 is a full open or close.
local function swipe_action(axis, key, scale)
    local function emit(phase, e, delta)
        hl.dispatch(hl.dsp.event(string.format("shellswipe %s %s %d %d", axis, phase, e.time_ms or 0, delta or 0)))
    end
    return {
        start = function(e) emit("start", e) end,
        -- Hundredths of a unit as an integer: no decimal separator to depend on the locale
        update = function(e) emit("update", e, math.floor(e.delta[key] * scale * 100 + 0.5)) end,
        finish = function(e) emit("end", e) end,
    }
end
hl.gesture({ fingers = 3, direction = "horizontal", action = swipe_action("h", "x", 1) })
hl.gesture({ fingers = 3, direction = "vertical", action = swipe_action("v", "y", 1) })

-- Mouse senses
for i = 1, 2 do
    local mousenames = { "logitech-g305", "input-remapper-logitech-g305-forwarded" }
    for _, suffix in ipairs({ "", "-1", "-2", "-3", "-4" }) do
        hl.device({
            name = mousenames[i] .. suffix,
            sensitivity = -0.6,
        })
    end
end

for i = 1, 4 do
    local mousenames = { "micro-star-int'l-co.--ltd.-msi-versa-frieren-edition", "micro-star-int'l-co.--ltd.-msi-versa-wireless-frieren-edition", "msi-versa-w-freiren-edition-mouse", "vsw-frieren-mouse" }
    for _, suffix in ipairs({ "", "-1", "-2", "-3", "-4" }) do
        hl.device({
            name = mousenames[i] .. suffix,
            sensitivity = -0.6,
        })
    end
end

-- Hyprgrass (everything below only applies if the plugin is loaded)
local function is_plugin_loaded(name)
    for _, plugin in ipairs(hl.get_loaded_plugins()) do
        if plugin.name == name then
            return true
        end
    end
    return false
end

if not is_plugin_loaded("hyprgrass") then
    return
end

hl.config({
    plugin = {
        hyprgrass = {
            sensitivity = 5.0,
            -- dismissSwipeWindow in the shell's SwipeGesture service must be at least this
            long_press_delay = 500,
            resize_on_border_long_press = true,
            edge_margin = 10,
        },
    },
})

-- tap with 2 fingers
hl.plugin.hyprgrass.bind {
    pattern = {kind = "tap", fingers = 2},
    action = hl.dsp.exec_cmd("ydotool click 0xC1"),
}

-- tap with 3 fingers
hl.plugin.hyprgrass.bind {
    pattern = {kind = "tap", fingers = 3},
    action = hl.dsp.global("quickshell:oskToggle"),
}

-- ==== Window Management ====
hl.plugin.hyprgrass.bind {
    pattern = {kind = "longpress", fingers = 2},
    mouse = true,
    action = hl.dsp.window.drag(),
}
hl.plugin.hyprgrass.bind {
    pattern = {kind = "longpress", fingers = 3},
    mouse = true,
    action = hl.dsp.window.resize(),
}

-- swipe right with 3 fingers: fullscreen
hl.plugin.hyprgrass.gesture {
    pattern = {kind = "swipe", fingers = 3, direction = "right"},
    action = "fullscreen",
}

-- swipe left with 3 fingers: maximize
hl.plugin.hyprgrass.bind {
    pattern = {kind = "swipe", fingers = 3, direction = "left"},
    action = hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }),
}
-- hl.plugin.hyprgrass.gesture {
--     pattern = {kind = "swipe", fingers = 3, direction = "left"},
--     action = "fullscreen",
--     mode = "maximize",
-- }
-- doesn't work rn for some reason

-- swipe up with 3 fingers: float
hl.plugin.hyprgrass.gesture {
    pattern = {kind = "swipe", fingers = 3, direction = "up"},
    action = "float",
}

-- swipe down with 3 fingers
hl.plugin.hyprgrass.gesture {
    pattern = {kind = "swipe", fingers = 3, direction = "down"},
    action = "close",
}

-- ==== Workspace Management ====
-- swipe up/down with 5 fingers: toggle scratchpad
hl.plugin.hyprgrass.gesture {
    pattern = {kind = "swipe", fingers = 5, direction = "vertical"},
    action = "special",
    workspace_name = "special",
}

-- swipe left/right with 5 fingers: switch workspace
hl.plugin.hyprgrass.gesture {
    pattern = {kind = "swipe", fingers = 5, direction = "horizontal"},
    action = "workspace",
}

-- swipe up/down with 4 fingers: send to/off scratchpad
hl.plugin.hyprgrass.bind {
    pattern = {kind = "swipe", fingers = 4, direction = "up"},
    action = hl.dsp.window.move({ workspace = "e+0" }),
}
hl.plugin.hyprgrass.bind {
    pattern = {kind = "swipe", fingers = 4, direction = "down"},
    action = hl.dsp.window.move({ workspace = "special:special" }),
}

-- swipe left/right with 4 fingers: send to neighboring workspace
hl.plugin.hyprgrass.bind {
    pattern = {kind = "swipe", fingers = 4, direction = "left"},
    action = hl.dsp.window.move({ workspace = "r-1" }),
}
hl.plugin.hyprgrass.bind {
    pattern = {kind = "swipe", fingers = 4, direction = "right"},
    action = hl.dsp.window.move({ workspace = "r+1" }),
}

-- swipe towards center from left/right edge: switch workspace
hl.plugin.hyprgrass.gesture {
    pattern = {kind = "edge", origin = "left", direction = "horizontal"},
    action = "workspace",
}
hl.plugin.hyprgrass.gesture {
    pattern = {kind = "edge", origin = "right", direction = "horizontal"},
    action = "workspace",
}
-- hl.plugin.hyprgrass.bind {
--     pattern = {kind = "edge", origin = "left", direction = "right"},
--     action = hl.dsp.focus({ workspace = "r-1" }),
-- }
-- hl.plugin.hyprgrass.bind {
--     pattern = {kind = "edge", origin = "right", direction = "left"},
--     action = hl.dsp.focus({ workspace = "r+1" }),
-- }

-- swipe down from top edge: drag the overview open
-- Touch deltas are screen px: at 0.75, a finger travel of 400 px is a full open.
local TOUCH_SWIPE_SCALE = 0.75
hl.plugin.hyprgrass.gesture {
    pattern = {kind = "edge", origin = "up", direction = "down"},
    action = swipe_action("v", "y", TOUCH_SWIPE_SCALE),
}

-- swipe from top edge horizontally: switch workspace
hl.plugin.hyprgrass.gesture {
    pattern = {kind = "edge", origin = "up", direction = "horizontal"},
    action = "workspace",
}

-- swipe up from bottom edge: toggle scratchpad
hl.plugin.hyprgrass.gesture {
    pattern = {kind = "edge", origin = "down", direction = "vertical"},
    action = "special",
    workspace_name = "special",
}

-- swipe horizontally along bottom edge: switch workspace
hl.plugin.hyprgrass.gesture {
    pattern = {kind = "edge", origin = "down", direction = "horizontal"},
    action = "workspace",
}

-- ==== App Management ====
hl.plugin.hyprgrass.bind {
    pattern = {kind = "edge", origin = "left", direction = "up"},
    action = hl.dsp.exec_cmd(browser),
}
hl.plugin.hyprgrass.bind {
    pattern = {kind = "edge", origin = "left", direction = "down"},
    action = hl.dsp.exec_cmd(textEditor),
}
hl.plugin.hyprgrass.bind {
    pattern = {kind = "edge", origin = "right", direction = "up"},
    action = hl.dsp.exec_cmd(fileManager),
}
hl.plugin.hyprgrass.bind {
    pattern = {kind = "edge", origin = "right", direction = "down"},
    action = hl.dsp.exec_cmd(terminal),
}