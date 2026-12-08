hl.window_rule({ match = { class = "^([Ss]potify)$" }, workspace = "special:special" })
hl.window_rule({ match = { class = "^(steam)$", title = "negative:^Steam$" }, float = true })
hl.window_rule({ match = { class = "^(Paradox Launcher)$" }, float = true })

-- The shell slides the sidebars itself (finger-following swipe)
hl.layer_rule({ match = { namespace = "quickshell:sidebarLeft" }, no_anim = true })
hl.layer_rule({ match = { namespace = "quickshell:sidebarRight" }, no_anim = true })
