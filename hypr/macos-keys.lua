-- macOS-style keyboard for Omarchy / Hyprland.
--
-- Physical keys (input.lua swaps them with kb_options = "altwin:swap_alt_win"):
--   Alt next to Space  -> SUPER  -> acts as  Cmd
--   Win                -> ALT    -> acts as  Option
--
-- Cmd + key is caught by Hyprland and re-sent to the focused app as the Linux
-- equivalent (usually Ctrl + key; Ctrl + Shift + key in terminals). The window
-- manager functions that used to sit on those keys move to Cmd + Ctrl / Cmd + Option.
--
-- Loaded from hyprland.lua BEFORE hypr.super-tab-switcher: hl.unbind matches a key
-- combo across all submaps, so unbinding SUPER + LEFT/RIGHT after the switcher's
-- submap exists would delete its arrow keys too.

local M = {}

-- ─── helpers ──────────────────────────────────────────────────────────────

local BROWSERS = {
  ["google-chrome"] = true, ["google-chrome-beta"] = true, ["google-chrome-unstable"] = true,
  chromium = true, ["brave-browser"] = true, ["vivaldi-stable"] = true,
  ["microsoft-edge"] = true, firefox = true,
}

local function active()
  return hl.get_active_window()
end

local function is_terminal(win)
  for _, tag in ipairs((win and win.tags) or {}) do
    if tag:gsub("%*$", "") == "terminal" then
      return true
    end
  end
  return false
end

local function is_browser(win)
  return win ~= nil and BROWSERS[win.class] == true
end

-- Press and release in one go. sendshortcut with explicit mods sends ONLY those
-- mods (the physically held SUPER is not included), so the app sees a clean chord.
-- Sending the release right away avoids the stuck/auto-repeating key that
-- send_shortcut can leave behind when Super is let go first.
local function tap(mods, key)
  hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "down" }))
  hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "up" }))
end

-- spec: { mods, key } or a function(win) returning { mods, key } / nil (= do nothing)
local function send(default, terminal)
  return function()
    local win = active()
    local s = default
    if terminal ~= nil and is_terminal(win) then
      s = terminal
    end
    if type(s) == "function" then
      s = s(win)
    end
    if s then
      tap(s[1], s[2])
    end
  end
end

local function rebind(keys, desc, dispatcher, opts)
  o.rebind(keys, desc, dispatcher, opts)
end

local REPEAT = { repeating = true }

-- ─── 1. Move window-manager functions out of the way ──────────────────────

-- Cmd+Ctrl+F = full screen, like macOS. Tiled full screen moves up a Shift.
rebind("SUPER + CTRL + F", "Full screen", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
rebind("SUPER + CTRL + SHIFT + F", "Tiled full screen", "omarchy-hyprland-window-tiled-fullscreen-toggle")
-- Cmd+Ctrl+Q = lock, like macOS. Cmd+Ctrl+L takes over workspace layout.
rebind("SUPER + CTRL + Q", "Lock system", "omarchy-system-lock")
rebind("SUPER + CTRL + L", "Cycle workspace layout", "omarchy-hyprland-workspace-layout-toggle")
rebind("SUPER + CTRL + J", "Toggle window split", hl.dsp.layout("togglesplit"))
rebind("SUPER + CTRL + G", "Toggle window grouping", hl.dsp.group.toggle())
rebind("SUPER + CTRL + K", "Keybindings", "omarchy-menu-keybindings")
rebind("SUPER + ALT + T", "Toggle window floating/tiling", hl.dsp.window.float({ action = "toggle" }))
rebind("SUPER + ALT + O", "Pop window out (float & pin)", "omarchy-hyprland-window-pop")
rebind("SUPER + ALT + P", "Pseudo window", hl.dsp.window.pseudo())
rebind("SUPER + ALT + S", "Toggle scratchpad", hl.dsp.workspace.toggle_special("scratchpad"))
rebind("SUPER + ALT + SHIFT + S", "Move window to scratchpad", hl.dsp.window.move({ workspace = "special:scratchpad", follow = false }))
rebind("SUPER + ALT + BACKSPACE", "Toggle transparency on a window", "omarchy-hyprland-window-transparency-toggle")
rebind("SUPER + CTRL + code:61", "Monitor scaling up", "omarchy-hyprland-monitor-scaling up")
rebind("SUPER + CTRL + SHIFT + code:59", "Dismiss, invoke, or focus last notification", { ipc = "notifications.act" })
-- Cmd+Ctrl+Space = emoji picker, like macOS (background switcher stays on Cmd+Ctrl+W).
rebind("SUPER + CTRL + SPACE", "Emojis", { panel = "omarchy.emojis" })

-- Window focus / swap: Cmd+arrows become text navigation (below).
for _, d in ipairs({ { "LEFT", "l" }, { "RIGHT", "r" }, { "UP", "u" }, { "DOWN", "d" } }) do
  rebind("SUPER + CTRL + " .. d[1], "Focus window " .. d[2], hl.dsp.focus({ direction = d[2] }))
  -- Replaces "Move window to monitor"; Omarchy writes it SHIFT-before-CTRL and
  -- unbind only matches that spelling.
  hl.unbind("SUPER + SHIFT + CTRL + " .. d[1])
  rebind("SUPER + CTRL + SHIFT + " .. d[1], "Swap window " .. d[2], hl.dsp.window.swap({ direction = d[2] }))
end

-- Workspaces: Ctrl+1..0 like macOS Spaces; Ctrl+Shift+1..0 moves the window there.
for workspace = 1, 10 do
  local key = "code:" .. tostring(workspace + 9)
  rebind("CTRL + " .. key, "Switch to workspace " .. workspace, o.workspaces.focus(workspace))
  rebind("CTRL + SHIFT + " .. key, "Move window to workspace " .. workspace, o.workspaces.move_window(workspace))
end

-- App launchers move from Cmd+Shift+X to Cmd+Ctrl+Shift+X. ChatGPT (A) and
-- Signal (G) are dropped there: Cmd+Ctrl+Shift+A/G already open Agent / Google Messages.
rebind("SUPER + CTRL + SHIFT + B", "Browser", { omarchy = "browser" })
rebind("SUPER + CTRL + SHIFT + N", "Editor", { omarchy = "editor" })
rebind("SUPER + CTRL + SHIFT + E", "Email", { webapp = "https://app.hey.com" })
rebind("SUPER + CTRL + SHIFT + C", "Calendar", { webapp = "https://app.hey.com/calendar/weeks/" })
-- Cmd+Ctrl+Shift+F was given to tiled full screen above; file manager keeps Cmd+Option+Shift+F (cwd)
-- and gets Cmd+Ctrl+Shift+D.
rebind("SUPER + CTRL + SHIFT + D", "File manager", { omarchy = "nautilus" })
if o.preinstalled_bindings_enabled() then
  rebind("SUPER + CTRL + SHIFT + Q", "Calculator", "omacalc")
  rebind("SUPER + CTRL + SHIFT + M", "Music", { omarchy = "spotify" })
  rebind("SUPER + CTRL + SHIFT + O", "Obsidian", { launch = "obsidian", focus = "^obsidian$" })
  rebind("SUPER + CTRL + SHIFT + W", "Omawrite", { launch = "omawrite" })
  rebind("SUPER + CTRL + SHIFT + Y", "YouTube", { webapp = "https://youtube.com/" })
  rebind("SUPER + CTRL + SHIFT + P", "Google Photos", { webapp = "https://photos.google.com/", focus = true })
  rebind("SUPER + CTRL + SHIFT + S", "Google Maps", { webapp = "https://maps.google.com/", focus = true })
  rebind("SUPER + CTRL + SHIFT + X", "X", { webapp = "https://x.com/" })
  rebind("SUPER + CTRL + SHIFT + T", "Activity", { tui = "btop" })
end

-- ─── 2. Cmd + letter → app ────────────────────────────────────────────────

-- Kept as window-manager keys with macOS meaning:
--   Cmd+Q close window, Cmd+M minimize, Cmd+H hide (= minimize), Cmd+W (below),
--   Cmd+Space Omarchy menu (Spotlight), Cmd+Tab window switcher.
-- Cmd+A/C/V/X are Omarchy's own "universal" clipboard binds and are left alone.
rebind("SUPER + H", "Hide window (minimize)", "omarchy-hyprland-window-minimize")

local LETTERS = "BDEFGIJKLNOPRSTUYZ"
for i = 1, #LETTERS do
  local k = LETTERS:sub(i, i)
  local opts = (k == "Z") and REPEAT or nil
  local default = { "CTRL", k }
  if k == "Y" then
    -- Chrome on macOS: Cmd+Y = History (Ctrl+H on Linux).
    default = function(win)
      return is_browser(win) and { "CTRL", "H" } or { "CTRL", "Y" }
    end
  end
  rebind("SUPER + " .. k, "Cmd+" .. k, send(default, { "CTRL SHIFT", k }), opts)
end

-- Cmd+Shift+letter → Ctrl+Shift+letter (Cmd+Shift+T reopen tab, +N incognito,
-- +Z redo, ...). Cmd+Shift+Q is deliberately left unbound: Ctrl+Shift+Q quits
-- Chrome on Linux without asking.
local SHIFT_LETTERS = "ABCDEFGHIJKLMNOPRSTUVWXYZ"
for i = 1, #SHIFT_LETTERS do
  local k = SHIFT_LETTERS:sub(i, i)
  rebind("SUPER + SHIFT + " .. k, "Cmd+Shift+" .. k, send({ "CTRL SHIFT", k }), (k == "Z") and REPEAT or nil)
end
hl.unbind("SUPER + SHIFT + Q")

-- Cmd+W: close tab in browsers/editors, close terminal tab, else close window.
local CLOSE_TAB_CLASSES = {
  cursor = true, code = true, ["code-oss"] = true, ["dev.zed.zed"] = true,
  zed = true, antigravity = true, obsidian = true, ["org.gnome.nautilus"] = true,
}
rebind("SUPER + W", "Close tab / window", function()
  local win = active()
  if is_terminal(win) then
    tap("CTRL SHIFT", "W")
  elseif is_browser(win) or (win and CLOSE_TAB_CLASSES[(win.class or ""):lower()]) then
    tap("CTRL", "W")
  else
    hl.dispatch(hl.dsp.window.close())
  end
end)

-- ─── 3. Cmd + digits / symbols ────────────────────────────────────────────

-- Cmd+1..9 → tab N (Ctrl+N in browsers/editors, Alt+N in Ghostty). Cmd+0 → reset zoom.
for n = 1, 10 do
  local digit = tostring(n % 10)
  local key = "code:" .. tostring(n + 9)
  rebind("SUPER + " .. key, "Cmd+" .. digit, send({ "CTRL", digit }, { "ALT", digit }))
end

-- Cmd+Shift+3/4/5 = screenshots, like macOS. Other Cmd+Shift+digits go to the app.
rebind("SUPER + SHIFT + code:12", "Screenshot full screen", "omarchy-capture-screenshot fullscreen")
rebind("SUPER + SHIFT + code:13", "Screenshot region", "omarchy-capture-screenshot region")
rebind("SUPER + SHIFT + code:14", "Capture menu", { menu = "capture" })
for _, n in ipairs({ 1, 2, 6, 7, 8, 9, 10 }) do
  local digit = tostring(n % 10)
  rebind("SUPER + SHIFT + code:" .. tostring(n + 9), "Cmd+Shift+" .. digit, send({ "CTRL SHIFT", digit }))
end

-- Zoom: Cmd+= / Cmd+- (plain-Super window resize goes; the Option/Ctrl variants stay).
rebind("SUPER + code:21", "Zoom in", send({ "CTRL", "equal" }), REPEAT)
rebind("SUPER + code:20", "Zoom out", send({ "CTRL", "minus" }), REPEAT)

rebind("SUPER + code:59", "Cmd+, (settings)", send({ "CTRL", "comma" }, false))
rebind("SUPER + code:61", "Cmd+/ (comment)", send({ "CTRL", "slash" }, false))

-- Cmd+[ / ] : back / forward in browsers, indent in editors.
rebind("SUPER + code:34", "Back / outdent", send(function(win)
  return is_browser(win) and { "ALT", "Left" } or { "CTRL", "bracketleft" }
end, false))
rebind("SUPER + code:35", "Forward / indent", send(function(win)
  return is_browser(win) and { "ALT", "Right" } or { "CTRL", "bracketright" }
end, false))
-- Cmd+Shift+[ / ] : previous / next tab.
rebind("SUPER + SHIFT + code:34", "Previous tab", send({ "CTRL SHIFT", "Tab" }))
rebind("SUPER + SHIFT + code:35", "Next tab", send({ "CTRL", "Tab" }))
-- Cmd+Option+← / → : previous / next tab.
rebind("SUPER + ALT + LEFT", "Previous tab", send({ "CTRL", "Prior" }))
rebind("SUPER + ALT + RIGHT", "Next tab", send({ "CTRL", "Next" }))
-- Cmd+Option+I / J / C : developer tools.
rebind("SUPER + ALT + I", "Developer tools", send({ "CTRL SHIFT", "I" }))
rebind("SUPER + ALT + J", "JavaScript console", send({ "CTRL SHIFT", "J" }))
rebind("SUPER + ALT + C", "Inspect element", send({ "CTRL SHIFT", "C" }))

-- ─── 4. Text navigation ───────────────────────────────────────────────────

-- Cmd+arrows: line / document start and end.
rebind("SUPER + LEFT", "Line start", send({ "", "Home" }), REPEAT)
rebind("SUPER + RIGHT", "Line end", send({ "", "End" }), REPEAT)
rebind("SUPER + UP", "Document start", send({ "CTRL", "Home" }, { "SHIFT", "Prior" }), REPEAT)
rebind("SUPER + DOWN", "Document end", send({ "CTRL", "End" }, { "SHIFT", "Next" }), REPEAT)
rebind("SUPER + SHIFT + LEFT", "Select to line start", send({ "SHIFT", "Home" }), REPEAT)
rebind("SUPER + SHIFT + RIGHT", "Select to line end", send({ "SHIFT", "End" }), REPEAT)
rebind("SUPER + SHIFT + UP", "Select to document start", send({ "CTRL SHIFT", "Home" }), REPEAT)
rebind("SUPER + SHIFT + DOWN", "Select to document end", send({ "CTRL SHIFT", "End" }), REPEAT)

-- Cmd+Backspace: delete to line start (Ctrl+U in terminals).
rebind("SUPER + BACKSPACE", "Delete to line start", function()
  if is_terminal(active()) then
    tap("CTRL", "U")
  else
    tap("SHIFT", "Home")
    tap("", "BackSpace")
  end
end, REPEAT)

-- Option+arrows: word jumps (Alt+B / Alt+F in terminals, which readline understands).
rebind("ALT + LEFT", "Word left", send({ "CTRL", "Left" }, { "ALT", "B" }), REPEAT)
rebind("ALT + RIGHT", "Word right", send({ "CTRL", "Right" }, { "ALT", "F" }), REPEAT)
rebind("ALT + SHIFT + LEFT", "Select word left", send({ "CTRL SHIFT", "Left" }, false), REPEAT)
rebind("ALT + SHIFT + RIGHT", "Select word right", send({ "CTRL SHIFT", "Right" }, false), REPEAT)
-- Option+Backspace / Delete: delete a word (terminals already do this natively).
rebind("ALT + BACKSPACE", "Delete word left", send({ "CTRL", "BackSpace" }, { "ALT", "BackSpace" }), REPEAT)
rebind("ALT + Delete", "Delete word right", send({ "CTRL", "Delete" }, { "ALT", "D" }), REPEAT)

return M
