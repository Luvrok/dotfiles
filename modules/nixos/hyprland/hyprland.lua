-- hyprland: dwm-like tags, scratchpads, with animations. the bar, the
-- wallpaper and the menus are quickshell, its config is `qs -c hyprland`

local mod = "SUPER"

-- quickshell ipc, see quickshell/shell.qml
local function qs(call)
    return hl.dsp.exec_cmd("qs -c hyprland ipc call " .. call)
end

---------------
---- look -----
---------------

hl.config({
    general = {
        border_size = 1,
        -- sway: gaps inner 10, outer 0. hyprland puts gaps_in on each side
        -- of a window and doesn't add it at the screen edge
        gaps_in = 5,
        gaps_out = 10,
        col = {
            active_border = "rgb(@sel-rgb@)",
            inactive_border = "rgb(@border-rgb@)",
        },
        -- dwm tile: master on the left, the stack on the right
        layout = "master",
    },

    decoration = {
        rounding = 0,
        shadow = { enabled = false },
        -- only the bar is frosted: a small blur for its light veil
        blur = { enabled = true, size = 4, passes = 2 },
        -- only kitty is see-through, through the opacity rule in the
        -- windows section below. every other window stays opaque,
        -- focused or not
        -- scratchpads and the quickshell menus dim what's under them
        dim_special = 0.25,
        dim_around = 0.25,
    },

    animations = { enabled = true },

    master = {
        mfact = 0.6,
        orientation = "left",
        -- new windows go to the bottom of the stack
        new_status = "slave",
    },

    misc = {
        -- the wallpaper is quickshell, this shows when the file is missing
        background_color = "rgb(@bg-rgb@)",
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        force_default_wallpaper = 0,
        -- hyprlock restores the lock after the locker dies and comes back
        allow_session_lock_restore = true,
    },

    render = {
        -- a fullscreen window must not switch the monitor to hdr (it
        -- re-inits the link: black for a moment, then dim), nor tell it the
        -- content type (the picture mode switch can blank it too)
        cm_auto_hdr = 0,
        send_content_type = false,
    },

    -- config errors at the bottom, like the notifications. hyprland's own
    -- notifications (lua errors, monitor modes, hyprctl notify) can't move,
    -- they're drawn at the top right
    debug = {
        error_position = 1,
        -- a workaround, not a preference: with the default full damage
        -- tracking 0.57.2 leaves stale regions on the screen after a window
        -- is moved back to the workspace it came from (a screenshot or a tag
        -- switch repaints them). monitor-wide damage hides it, at the cost of
        -- a full repaint on every change. drop this once hyprland is fixed
        damage_tracking = 1,
    },

    binds = {
        -- a shown scratchpad hides when the tag changes, like in sway
        hide_special_on_workspace_change = true,
        -- $mod + wheel goes through the tags, 300 ms a step is slow
        scroll_event_delay = 150,
    },

    input = {
        kb_layout = "us,ru",
        -- win+space switches the layout, so $mod+space binds are dead like in sway
        kb_options = "grp:win_space_toggle",
        follow_mouse = 1,
    },
})

-- animations (speed is in
-- 100 ms). ease out for moves, ease in-out for fade in, linear fade out
hl.curve("out", { type = "bezier", points = { { 0.33, 1 }, { 0.68, 1 } } })
hl.curve("inout", { type = "bezier", points = { { 0.4, 0 }, { 0.2, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })

-- tag switch: a 6% drift toward the new tag plus a fade
hl.animation({ leaf = "workspaces", enabled = true, speed = 2.5, bezier = "out", style = "slidefade 6%" })
-- scratchpad: slides down like a new window, sinks when it hides
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 2.5, bezier = "out", style = "slidefadevert top 6%" })
-- windows can't drift a bit in hyprland, a small pop in and out instead
hl.animation({ leaf = "windowsIn", enabled = true, speed = 2.5, bezier = "out", style = "popin 94%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2.5, bezier = "out", style = "popin 94%" })
-- tiles glide to their new place
hl.animation({ leaf = "windowsMove", enabled = true, speed = 2.5, bezier = "out" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 2.5, bezier = "inout" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 1.5, bezier = "linear" })
-- quickshell menus pop like the windows, short fades for app popups
hl.animation({ leaf = "layers", enabled = true, speed = 2.5, bezier = "out", style = "popin 94%" })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 2.5, bezier = "inout" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.5, bezier = "linear" })
hl.animation({ leaf = "fadePopupsIn", enabled = true, speed = 0.8, bezier = "inout" })
hl.animation({ leaf = "fadePopupsOut", enabled = true, speed = 0.6, bezier = "linear" })
-- fades the monocle hide, which used to switch at once like sway's tabs.
-- window opacity does not change here: only kitty is see-through
hl.animation({ leaf = "fadeSwitch", enabled = true, speed = 2.5, bezier = "inout" })
-- border color changes at once
hl.animation({ leaf = "border", enabled = false })
hl.animation({ leaf = "borderangle", enabled = false })

-- the bar and the video wallpaper just appear. the quickshell menus sit under
-- the bar on the right, they slide in from the right edge and fade, like a tag
-- switch drifts
hl.layer_rule({ match = { namespace = "^(bar|mpvpaper|photo|shot)$" }, no_anim = true })
-- the bar's veil blurs the wallpaper behind it; the other layers stay clear
hl.layer_rule({ match = { namespace = "^bar$" }, blur = true })
hl.layer_rule({ match = { namespace = "^menu$" }, animation = "slide right", dim_around = true })
-- the wallpaper picker (WallMenu.qml), centered under the top edge
hl.layer_rule({ match = { namespace = "^wall-menu$" }, no_anim = true })
-- the notification popup stays mapped and slides itself (NotifyPopup.qml):
-- a layer that unmaps while a menu holds its focus grab clears the grab,
-- the menu closed whenever a popup ran out
hl.layer_rule({ match = { namespace = "^notification$" }, no_anim = true })

-- xwayland apps (nsxiv) read colors and fonts from ~/.Xresources, xrdb
-- below. xwayland starts with hyprland and stays
hl.env("XCURSOR_THEME", "Vanilla-DMZ")
hl.env("XCURSOR_SIZE", "32")
-- chromium and electron apps on wayland (nixos wrappers read it)
hl.env("NIXOS_OZONE_WL", "1")
-- qt5 apps without the wayland plugin fall back to x11
hl.env("QT_QPA_PLATFORM", "wayland;xcb")

------------------
---- monitors ----
------------------

-- DP-1 is the main one on the right, DP-2 on the left. DP-1 is the first
-- connector, so the session starts on it: the focus, the cursor, new windows
hl.monitor({ output = "DP-1", mode = "2560x1440@120", position = "2560x0", scale = 1 })
hl.monitor({ output = "DP-2", mode = "2560x1440@120", position = "0x0", scale = 1 })
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

------------------
---- tags --------
------------------

-- dwm-like tags: every monitor has its own 1..9. the main one is 1..9, the
-- second one 11..19, the bar shows 1..9 on both. $mod+N goes to `r~N`, the
-- Nth workspace that this monitor may hold, so these pins do the mapping.
-- 10 is pinned too, so the second monitor starts at 11. when a monitor is
-- unplugged its pins don't count and the other one gets 1..9
for i = 1, 10 do
    hl.workspace_rule({ workspace = tostring(i), monitor = "DP-1" })
end
for i = 11, 19 do
    hl.workspace_rule({ workspace = tostring(i), monitor = "DP-2" })
end
hl.workspace_rule({ workspace = "1", default = true })
hl.workspace_rule({ workspace = "11", default = true })

-- monocle (sway's tabbed without tab bars, the bar has the titles): tags 1,
-- 2, 9 on both monitors. no gaps and no border, like smart_no_gaps
for _, ws in ipairs({ "1", "2", "9", "11", "12", "19" }) do
    hl.workspace_rule({ workspace = ws, layout = "monocle", gaps_in = 0, gaps_out = 0, border_size = 0 })
end

-- floating windows keep their border on monocle tags
hl.window_rule({ match = { float = true }, border_size = 1 })

-------------------
---- windows ------
-------------------

-- a pattern has to match the whole class or title, not a part like in sway.
-- qbittorrent's app_id is org.qbittorrent.qBittorrent
hl.window_rule({ match = { class = "^obsidian$" }, workspace = "2 silent" })
hl.window_rule({ match = { class = ".*qBittorrent$" }, workspace = "9 silent" })
hl.window_rule({ match = { class = "^v2rayN$" }, workspace = "9 silent" })

-- not pinned, so it can go fullscreen. $mod+shift+p sends it to the other
-- monitor fullscreen and back
hl.window_rule({ match = { title = "^Picture-in-Picture$" }, float = true, size = { 720, 400 } })
-- mpv picture-in-picture (the librewolf mpv-pip extension, ctrl+alt+p):
-- small in the bottom-right corner 10 px from the edges, no focus steal
hl.window_rule({
    match = { class = "^mpv-pip$" },
    float = true,
    size = { 720, 405 },
    move = { "monitor_w - window_w - 10", "monitor_h - window_h - 10" },
    no_initial_focus = true,
    border_size = 0,
})
hl.window_rule({ match = { title = ".*termfilechooser.*" }, float = true, size = { 1000, 700 }, center = true })
hl.window_rule({ match = { class = "^dragon-drop$" }, float = true, center = true })
hl.window_rule({ match = { class = "^ffplay$", title = "^android-webcam$" }, float = true })
-- kodi (Luvrok/kodi) is the tv's app: always the whole monitor, floating
-- at monitor size with no border (kodi's own fullscreen request is
-- suppressed, and a tiled one gives it gaps first: two resizes at open,
-- the skin reloads on each and the startup flashes)
hl.window_rule({
    match = { class = "^[Kk]odi$" },
    float = true,
    size = "monitor_w monitor_h",
    move = "0 0",
    border_size = 0,
})

-- kitty is opaque when focused and only slightly see-through otherwise:
-- 98% keeps the dark wallpaper from banding through the window
hl.window_rule({
    match = { class = "^(kitty|spterm|spdotfiles|rangerterm|spnix|movies)$" },
    opacity = "1.0 override 0.98 override",
    no_blur = true,
})

-- apps ask to be maximized (kitty after a nixpkgs update): a maximized window
-- covers the tag like monocle with gaps, the master goes under it, and a
-- scratchpad fills the screen. tiles and floats keep their size instead
hl.window_rule({ match = { class = ".*" }, suppress_event = "maximize" })

-- telegram's media viewer: the app thinks it's fullscreen, hyprland keeps it
-- a floating window under the bar, so the windows behind stay visible and
-- it pops in like any window
hl.window_rule({
    match = { class = "^org\\.telegram\\.desktop$", title = "^(Media viewer|Просмотр медиа)$" },
    float = true,
    fullscreen_state = "0 2",
    suppress_event = "fullscreen maximize",
    move = "0 0",
    size = "monitor_w monitor_h",
    border_size = 0,
})

-- fullscreen games get their idle inhibitor here; browsers, kodi and mpv
-- send their own via the idle-inhibit protocol while playing, and a paused
-- fullscreen video or a focused fakefs window must not keep the screens on
hl.window_rule({ match = { class = "^(steam_app_.*|gamescope)$" }, idle_inhibit = "fullscreen" })

-- fake fullscreen ($mod+y, and what apps ask for): the app thinks it's
-- fullscreen, hyprland keeps it a floating window the size of the monitor
-- over the bar (it's on the bottom layer). real fullscreen fades out every
-- other window of the tag and the bar, the wallpaper showed while the window
-- grew. this one glides in and out like a tile, the windows behind stay.
-- apps' requests only change what they're told (sync_fullscreen off), the
-- update_rules event sees that and floats or tiles them. games get real
-- fullscreen, $mod+shift+y gives it to anything
hl.window_rule({ match = { class = ".*" }, sync_fullscreen = false })
hl.window_rule({ match = { tag = "fakefs" }, border_size = 0 })

local real_fullscreen = { "^steam_app_", "^gamescope$" }

-- address -> how it was: floating, the spot relative to its monitor, the
-- place among the tiles
local fakefs = {}

-- master's order: the masters, then the stack, top to bottom
local function tiled_order(ws)
    local list = {}
    for _, o in ipairs(hl.get_workspace_windows(ws)) do
        if not o.floating and o.layout then
            list[#list + 1] = o
        end
    end
    table.sort(list, function(a, b)
        local am, bm = a.layout.is_master == true, b.layout.is_master == true
        if am ~= bm then
            return am
        end
        return a.at.y < b.at.y
    end)
    return list
end

-- the dispatcher leaves sync on for a window whose two states match, then
-- an app's own request would be real fullscreen. unset: the rule above again
local function fs_state(w, internal, client)
    hl.dispatch(hl.dsp.window.fullscreen_state({ internal = internal, client = client, action = "set", window = w }))
    hl.dispatch(hl.dsp.window.set_prop({ prop = "sync_fullscreen", value = "unset", window = w }))
end

-- the window floats first and then is told it's fullscreen, like telegram's
-- viewer: the state lives with the layout that has the window. an app's own
-- request left it with master's, so that one is taken back first
local function fakefs_enter(w)
    local m = w.monitor
    if fakefs[w.address] or not m then
        return
    end
    local rec = { floating = w.floating, x = w.at.x - m.x, y = w.at.y - m.y, w = w.size.x, h = w.size.y }
    if not w.floating and w.workspace and w.workspace.tiled_layout == "master" then
        for i, o in ipairs(tiled_order(w.workspace)) do
            if o.address == w.address then
                rec.index = i
            end
        end
    end
    fakefs[w.address] = rec
    if w.fullscreen_client ~= 0 and not w.floating then
        fs_state(w, 0, 0)
    end
    if w.floating then
        hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = w }))
    else
        hl.dispatch(hl.dsp.window.float({ action = "enable", window = w }))
    end
    hl.dispatch(hl.dsp.window.tag({ tag = "+fakefs", window = w }))
    hl.dispatch(hl.dsp.window.resize({ x = m.width / m.scale, y = m.height / m.scale, window = w }))
    hl.dispatch(hl.dsp.window.move({ x = m.x, y = m.y, window = w }))
    fs_state(w, 0, 2)
end

local function fakefs_exit(w)
    local rec = fakefs[w.address]
    if not rec then
        return
    end
    fakefs[w.address] = nil
    fs_state(w, 0, 0)
    hl.dispatch(hl.dsp.window.tag({ tag = "-fakefs", window = w }))
    if rec.floating then
        -- where it was on the monitor it's on now
        local m = w.monitor
        hl.dispatch(hl.dsp.window.resize({ x = rec.w, y = rec.h, window = w }))
        hl.dispatch(hl.dsp.window.move({ x = m.x + rec.x, y = m.y + rec.y, window = w }))
        return
    end
    -- a tile comes back at the end of the stack, swaps take it to its place.
    -- a swap warps the cursor, it goes back after
    hl.dispatch(hl.dsp.window.float({ action = "disable", window = w }))
    if not rec.index or not w.workspace or w.workspace.tiled_layout ~= "master" then
        return
    end
    local list = tiled_order(w.workspace)
    local at
    for i, o in ipairs(list) do
        if o.address == w.address then
            at = i
        end
    end
    if not at or at <= rec.index then
        return
    end
    local cursor = hl.get_cursor_pos()
    for i = at - 1, rec.index, -1 do
        hl.dispatch(hl.dsp.window.swap({ window = w, target = list[i] }))
    end
    if cursor then
        hl.dispatch(hl.dsp.cursor.move({ x = cursor.x, y = cursor.y }))
    end
end

-- a silent move (follow = false) ends the window's fullscreen in hyprland:
-- the state lives with the workspace. the non-silent move puts the internal
-- mode back itself, but not the client one, and a fake fullscreen is not
-- fullscreen at all, so the state is saved before and put back after:
-- a fake one is fitted to the new monitor (fakefs_exit puts the window
-- where it was on the monitor it's on then), a real one is set again. done
-- in the same call, the update_rules timer of fakefs_sync runs after it and
-- sees a window that is still fullscreen
local function fs_save(w)
    if not w then
        return nil
    end
    return { fake = fakefs[w.address] ~= nil, internal = w.fullscreen, client = w.fullscreen_client }
end

local function fs_restore(w, st)
    if not w or not st then
        return
    end
    if st.fake then
        local m = w.monitor
        if not fakefs[w.address] or not m then
            return
        end
        hl.dispatch(hl.dsp.window.resize({ x = m.width / m.scale, y = m.height / m.scale, window = w }))
        hl.dispatch(hl.dsp.window.move({ x = m.x, y = m.y, window = w }))
        fs_state(w, 0, 2)
    elseif st.internal ~= 0 then
        fs_state(w, st.internal, st.client)
    end
end

local function wants_real(w)
    if w.content_type == "game" then
        return true
    end
    for _, class in ipairs(real_fullscreen) do
        if (w.class or ""):find(class) then
            return true
        end
    end
    return false
end

-- an app asked for fullscreen or left it, only its client state changed
local function fakefs_sync(w)
    if not w.mapped then
        return
    end
    local client, internal, fake = w.fullscreen_client, w.fullscreen, fakefs[w.address] ~= nil
    if client == 2 and internal == 0 and not fake then
        if wants_real(w) then
            fs_state(w, 2, 2)
        else
            fakefs_enter(w)
        end
    elseif client == 0 and internal == 2 then
        fs_state(w, 0, 0)
        fakefs_exit(w)
    elseif client == 0 and fake then
        fakefs_exit(w)
    end
end

-- fires after every rule recheck, so check cheap first. the change is done
-- a moment later, not in the middle of hyprland applying the rules
hl.on("window.update_rules", function(w)
    local client, internal, fake = w.fullscreen_client, w.fullscreen, fakefs[w.address] ~= nil
    if (client == 2 and internal == 0 and not fake) or (client == 0 and (internal == 2 or fake)) then
        hl.timer(function()
            fakefs_sync(w)
        end, { timeout = 1, type = "oneshot" })
    end
end)

hl.on("window.close", function(w)
    if w.address then
        fakefs[w.address] = nil
    end
end)

-- scratchpads are special workspaces, a toggle on an empty one starts its
-- app. kitty --class sets the app_id
local scratchpads = {
    spterm = "kitty --class spterm --name spterm --title scratchpad",
    spdotfiles = "kitty --class spdotfiles --name spdotfiles --title dotfiles -e sh -c 'cd ~/HOME/infra/dotfiles && nvim'",
    rangerterm = "kitty --class rangerterm --name rangerterm --title ranger -e sh -c 'cd && yazi'",
    -- a mini terminal for the nix menu's builds (quickshell scripts/nixrun
    -- types into it over kitty's remote control)
    spnix = "kitty --class spnix --name spnix --title nix -o font_size=8 -o allow_remote_control=socket-only --listen-on unix:@hypr-nix",
}
for name in pairs(scratchpads) do
    hl.window_rule({ match = { class = "^" .. name .. "$" }, workspace = "special:" .. name })
end
-- a scratchpad's workspace that comes up empty starts its app
hl.on("workspace.created", function(ws)
    local cmd = scratchpads[(ws.name or ""):gsub("^special:", "")]
    if cmd and ws.is_empty then
        hl.exec_cmd(cmd)
    end
end)
hl.window_rule({
    match = { class = "^(spterm|spdotfiles|rangerterm)$" },
    float = true,
    size = { 1280, 910 },
    center = true,
})
-- where the menus are: under the bar on the right
hl.window_rule({
    match = { class = "^spnix$" },
    float = true,
    size = { 760, 420 },
    move = { "monitor_w - window_w - 10", "34" },
})

-------------------
---- binds --------
-------------------

-- binds go by the key of the first layout (us), so they work on ru too

-- programs. us for typing, then back to what it was
hl.bind(mod .. " + p", function()
    hl.dispatch(hl.dsp.exec_cmd("hyprctl switchxkblayout all 0"))
    hl.dispatch(qs("menu open run"))
end)
hl.bind(mod .. " + SHIFT + t", hl.dsp.exec_cmd("hyprctl switchxkblayout all 0; kitty"))

hl.bind(mod .. " + c", qs("menu open clip"))
hl.bind(mod .. " + SHIFT + f", qs("menu open librewolf"))
hl.bind(mod .. " + w", qs("menu open power"))
hl.bind(mod .. " + b", qs("menu open bluetooth"))
hl.bind(mod .. " + SHIFT + w", hl.dsp.exec_cmd("webcam"))
hl.bind(mod .. " + r", qs("menu open record"))
hl.bind(mod .. " + SHIFT + r", qs("record stop"))
hl.bind(mod .. " + u", qs("menu open pass"))
hl.bind(mod .. " + CTRL + k", qs("menu open kill"))
hl.bind(mod .. " + SHIFT + u", qs("menu open nix"))
hl.bind(mod .. " + SHIFT + d", qs("menu open audio"))
hl.bind(mod .. " + CTRL + w", qs("menu open wifi"))
hl.bind(mod .. " + Escape", qs("menu open system"))
hl.bind(mod .. " + SHIFT + Escape", qs("menu open processes"))
hl.bind(mod .. " + CTRL + c", qs("menu open calendar"))
hl.bind(mod .. " + n", qs("menu open notifications"))
-- the small tools: emoji, calc, color, ocr, shot
hl.bind(mod .. " + a", qs("menu open tools"))
-- every window of every tag, like alt-tab
hl.bind(mod .. " + x", qs("menu open windows"))
-- the keys of hyprland, librewolf and nvim (quickshell/keys.conf)
hl.bind(mod .. " + slash", qs("menu open keys"))
-- jarvis, the voice assistant: the menu doesn't listen until r
hl.bind(mod .. " + CTRL + j", qs("menu open jarvis"))
hl.bind(mod .. " + SHIFT + n", qs("notifications close"))
hl.bind(mod .. " + o", hl.dsp.exec_cmd("kitty --class movies -e yazi /media/outer-1"))
-- the same folders as a library, kodi
hl.bind(mod .. " + SHIFT + o", hl.dsp.exec_cmd("kodi"))

-- print: the screenshot (quickshell Shot.qml, frozen like flameshot). $mod+print:
-- the text of a region to the clipboard, esc in slurp does nothing
hl.bind("Print", qs("shot take"))
hl.bind(mod .. " + Print", hl.dsp.exec_cmd(
    [[g=$(slurp) && grim -g "$g" - | tesseract -l eng+rus stdin stdout 2>/dev/null | wl-copy && notify-send OCR "Text copied"]]))

-- XF86. volume and brightness go on while the key is held (the keyboard's
-- repeat rate), on the lock screen too
local held = { repeating = true, locked = true }
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("volume mute"), { locked = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("volume down"), held)
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("volume up"), held)
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightness up"), held)
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightness down"), held)

-- monitors: the main one runs at 120 Hz next to the second one and at 240 Hz alone
hl.bind(mod .. " + F7", function()
    hl.monitor({ output = "DP-2", mode = "2560x1440@120", disabled = false })
    hl.monitor({ output = "DP-1", mode = "2560x1440@120" })
end)
hl.bind(mod .. " + SHIFT + F7", function()
    hl.monitor({ output = "DP-2", disabled = true })
    hl.monitor({ output = "DP-1", mode = "2560x1440@240" })
end)

-- scratchpads: show/hide, start the app if it's not there
hl.bind(mod .. " + g", hl.dsp.workspace.toggle_special("spterm"))
hl.bind(mod .. " + v", hl.dsp.workspace.toggle_special("spdotfiles"))
hl.bind(mod .. " + e", hl.dsp.workspace.toggle_special("rangerterm"))
hl.bind(mod .. " + CTRL + u", hl.dsp.workspace.toggle_special("spnix"))

-- setscratch: focused window goes to the $mod+g scratchpad
hl.bind(mod .. " + CTRL + g", function()
    hl.dispatch(hl.dsp.window.float({ action = "enable" }))
    hl.dispatch(hl.dsp.window.resize({ x = 1280, y = 910 }))
    hl.dispatch(hl.dsp.window.center())
    hl.dispatch(hl.dsp.window.move({ workspace = "special:spterm", follow = false }))
end)
-- removescratch: a $mod+g window becomes a tile on this tag, $mod+g opens a new one
hl.bind(mod .. " + SHIFT + g", function()
    local w = hl.get_active_window()
    local ws = hl.get_active_workspace()
    if w and ws and w.workspace and w.workspace.name == "special:spterm" then
        hl.dispatch(hl.dsp.window.move({ workspace = ws.id }))
        hl.dispatch(hl.dsp.window.float({ action = "disable" }))
    end
end)

-- hide / showall: per tag, a hidden window waits in special:hide_<tag> and
-- comes back tiled or floating as it was
hl.bind(mod .. " + CTRL + h", function()
    local ws = hl.get_active_workspace()
    if ws and hl.get_active_window() then
        hl.dispatch(hl.dsp.window.move({ workspace = "special:hide_" .. ws.id, follow = false }))
    end
end)
hl.bind(mod .. " + CTRL + s", function()
    local ws = hl.get_active_workspace()
    local hidden = ws and hl.get_workspace("special:hide_" .. ws.id)
    if not hidden then
        return
    end
    for _, w in ipairs(hl.get_workspace_windows(hidden)) do
        hl.dispatch(hl.dsp.window.move({ window = w, workspace = ws.id, follow = false }))
    end
end)

-- tiling <-> floating focus
hl.bind(mod .. " + semicolon", function()
    local w = hl.get_active_window()
    local floating = w ~= nil and w.floating
    hl.dispatch(hl.dsp.window.cycle_next({ tiled = floating, floating = not floating }))
end)

-- windows
hl.bind(mod .. " + SHIFT + b", qs("bar toggle"))
-- the live wallpaper picker, see WallMenu.qml
hl.bind(mod .. " + SHIFT + m", qs("menu open wall"))
-- fake fullscreen, see the windows section. $mod+shift+y: real
-- fullscreen for games (direct scanout, the windows behind fade out while
-- it grows). a fake one comes back once the real one ends
hl.bind(mod .. " + y", function()
    local w = hl.get_active_window()
    if not w then
        return
    end
    if fakefs[w.address] then
        fakefs_exit(w)
    elseif w.fullscreen ~= 0 then
        fs_state(w, 0, 0)
    else
        fakefs_enter(w)
    end
end)
hl.bind(mod .. " + SHIFT + y", function()
    local w = hl.get_active_window()
    if not w then
        return
    end
    if w.fullscreen == 2 then
        fs_state(w, 0, fakefs[w.address] and 2 or 0)
    else
        fs_state(w, 2, 2)
    end
end)

-- picture-in-picture (alt+p in librewolf): to the other monitor and
-- fullscreen there, again: back to its size and the monitor it came from.
-- the focus stays where it is
hl.bind(mod .. " + SHIFT + p", function()
    local pip
    for _, w in ipairs(hl.get_windows()) do
        if w.title == "Picture-in-Picture" then
            pip = w
        end
    end
    if not pip or not pip.monitor then
        return
    end
    local other
    for _, m in ipairs(hl.get_monitors()) do
        if m.name ~= pip.monitor.name then
            other = m
        end
    end
    if fakefs[pip.address] then
        fakefs_exit(pip)
        if other then
            hl.dispatch(hl.dsp.window.move({ monitor = other.name, follow = false, window = pip }))
        end
    else
        if other then
            hl.dispatch(hl.dsp.window.move({ monitor = other.name, follow = false, window = pip }))
        end
        fakefs_enter(pip)
    end
end)

-- focusstack / pushstack: master, then the stack top to bottom, both wrap
hl.bind(mod .. " + j", hl.dsp.layout("cyclenext"))
hl.bind(mod .. " + k", hl.dsp.layout("cycleprev"))
-- the same on the mouse's side buttons, forward goes like k
hl.bind(mod .. " + mouse:275", hl.dsp.layout("cyclenext"))
hl.bind(mod .. " + mouse:276", hl.dsp.layout("cycleprev"))
hl.bind(mod .. " + SHIFT + j", hl.dsp.layout("swapnext"))
hl.bind(mod .. " + SHIFT + k", hl.dsp.layout("swapprev"))

-- floating windows get resized by 5% of a 2560x1440 monitor. tiles: h/l
-- are dwm's setmfact (layoutmsg mfact animates, a window resize in master
-- jumps), shift+h/l do nothing, no setcfact. monocle has no mfact
local function resize(x, y, mfact)
    return function()
        local w = hl.get_active_window()
        if w and w.floating then
            hl.dispatch(hl.dsp.window.resize({ x = x, y = y, relative = true }))
        elseif w and mfact and w.workspace and w.workspace.tiled_layout == "master" then
            hl.dispatch(hl.dsp.layout("mfact " .. mfact))
        end
    end
end
hl.bind(mod .. " + l", resize(-128, 0, "+0.05"))
hl.bind(mod .. " + h", resize(128, 0, "-0.05"))
hl.bind(mod .. " + SHIFT + h", resize(0, 72))
hl.bind(mod .. " + SHIFT + l", resize(0, -72))

-- incnmaster / decnmaster
hl.bind(mod .. " + i", hl.dsp.layout("addmaster"))
hl.bind(mod .. " + d", hl.dsp.layout("removemaster"))

hl.bind(mod .. " + SHIFT + c", hl.dsp.window.close())
-- previous tag of this monitor
hl.bind(mod .. " + Tab", hl.dsp.focus({ workspace = "previous_per_monitor" }))
-- $mod + wheel: the next or previous tag with windows on this monitor, wraps
hl.bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "m+1" }))
hl.bind(mod .. " + mouse_up", hl.dsp.focus({ workspace = "m-1" }))

-- setlayout: tile / monocle for this tag, until a reload. the event tells
-- the bar to redraw its layout symbol
local function set_layout(layout, gaps_in, gaps_out, border)
    return function()
        local ws = hl.get_active_workspace()
        if not ws then
            return
        end
        hl.workspace_rule({
            workspace = tostring(ws.id),
            layout = layout,
            gaps_in = gaps_in,
            gaps_out = gaps_out,
            border_size = border,
        })
        hl.dispatch(hl.dsp.event("layout"))
    end
end
hl.bind(mod .. " + t", set_layout("master", 5, 10, 1))
hl.bind(mod .. " + m", set_layout("monocle", 0, 0, 0))

hl.bind(mod .. " + f", hl.dsp.window.center())
hl.bind(mod .. " + s", hl.dsp.window.pin())

-- focusmon / tagmon: the window goes to the open tag of the next
-- monitor. +1/-1 wrap like dwm, l/r stop at the screen edge
hl.bind(mod .. " + comma", hl.dsp.focus({ monitor = "-1" }))
hl.bind(mod .. " + period", hl.dsp.focus({ monitor = "+1" }))
local function movemon(dir)
    return function()
        local w = hl.get_active_window()
        local st = fs_save(w)
        hl.dispatch(hl.dsp.window.move({ monitor = dir }))
        fs_restore(w, st)
    end
end
hl.bind(mod .. " + SHIFT + comma", movemon("-1"))
hl.bind(mod .. " + SHIFT + period", movemon("+1"))

-- tagmonstay: the window stays the focused one of the tag it lands on, like
-- dwm. focusing it marks it as that tag's last window, then focus and the
-- cursor come back. a plain move onto a scratchpad or a fullscreen window,
-- focusing would close or unfullscreen them
local function tagmonstay(dir)
    return function()
        local w = hl.get_active_window()
        local mon = hl.get_active_monitor()
        local target = hl.get_monitor(dir)
        local cursor = hl.get_cursor_pos()
        if not w or not mon or not target or target.name == mon.name then
            return
        end
        local ws = target.active_workspace
        if target.active_special_workspace or not ws or ws.has_fullscreen then
            hl.dispatch(hl.dsp.window.move({ monitor = target.name, follow = false }))
            return
        end
        local st = fs_save(w)
        if w.workspace and w.workspace.windows == 1 then
            -- the last window of its tag: a silent move and a focus don't
            -- stick then, so move it like $mod+shift does
            hl.dispatch(hl.dsp.window.move({ monitor = target.name }))
            fs_restore(w, st)
        else
            hl.dispatch(hl.dsp.window.move({ monitor = target.name, follow = false }))
            fs_restore(w, st)
            hl.dispatch(hl.dsp.focus({ window = w }))
        end
        hl.dispatch(hl.dsp.focus({ monitor = mon.name }))
        if cursor then
            hl.dispatch(hl.dsp.cursor.move({ x = cursor.x, y = cursor.y }))
        end
    end
end
hl.bind(mod .. " + CTRL + comma", tagmonstay("-1"))
hl.bind(mod .. " + CTRL + period", tagmonstay("+1"))

-- reload / quit
hl.bind(mod .. " + F5", hl.dsp.exec_cmd("hyprctl reload"))
hl.bind(mod .. " + CTRL + SHIFT + q", hl.dsp.exec_cmd("hyprctl reload"))
hl.bind(mod .. " + SHIFT + BackSpace", hl.dsp.exit())

-- view / tag / tagswitch, on this monitor
for i = 1, 9 do
    hl.bind(mod .. " + " .. i, hl.dsp.focus({ workspace = "r~" .. i }))
    hl.bind(mod .. " + SHIFT + " .. i, hl.dsp.window.move({ workspace = "r~" .. i, follow = false }))
    hl.bind(mod .. " + ALT + " .. i, hl.dsp.window.move({ workspace = "r~" .. i }))
end

-- mouse: move and resize with $mod, tiles too. middle click floats
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
hl.bind(mod .. " + mouse:274", hl.dsp.window.float())

-------------------
---- autostart ----
-------------------

-- x resources for xwayland apps, clipboard history, screen off after 5 min
-- unless audio plays, night colors.
-- hyprland-session.target pulls in graphical-session.target, see default.nix
hl.on("hyprland.start", function()
    hl.exec_cmd("systemctl --user start hyprland-session.target")
    -- the theme of the session (modules/nixos/appearance): the borders here
    -- are the configured theme's, a runtime switch from the menu is
    -- remembered in ~/.local/state/hypr-theme and this applies it again, the
    -- font the same way (~/.local/state/hypr-font)
    hl.exec_cmd("theme-apply")
    hl.exec_cmd("font-apply")
    hl.exec_cmd("xrdb -merge ~/.Xresources")
    hl.exec_cmd("wl-paste --watch cliphist -max-items 200 store")
    -- the idle timer (hypridle.conf): after 10 min of no input the session
    -- locks with hyprlock and the screens go off, any input brings them back
    -- to the lock screen. a playing video holds the timer: hypridle serves
    -- org.freedesktop.ScreenSaver, the api browsers and mpv use, and reads
    -- logind's idle inhibitors
    hl.exec_cmd("hypridle")
    -- not gammastep: it re-applies the gamma ramp on every output every 5 s
    -- (SLEEP_DURATION in its main loop), and with two monitors those commits
    -- were dropping frames and lagging the compositor. wlsunset only touches
    -- the gamma around sunrise and sunset. night 4000K, day 5000K
    hl.exec_cmd("wlsunset -l 59.9343 -L 30.3351 -t 4000 -T 5000")
    hl.exec_cmd("qs -c hyprland")
end)

hl.on("hyprland.shutdown", function()
    hl.exec_cmd("systemctl --user stop hyprland-session.target")
end)
