-- Keep only your personal input overrides here. Uncommented settings below
-- replace Omarchy's defaults.

-- macOS-style natural (inverse) scrolling.
hl.config({
  input = {
    -- macOS-style bottom row (swap Alt <-> Win) and Caps Lock for CJK toggle
    -- (Shift + Caps Lock toggles real Caps Lock; see ~/.config/xkb/symbols/custom).
    kb_options = "altwin:swap_alt_win,custom:caps_im",

    -- Pointers without their own device rule below (trackpoint, other mice):
    -- adaptive acceleration. sensitivity shifts libinput's curve: + accelerates
    -- sooner and higher, - decelerates more and accelerates later. The touchpad
    -- and the MX Anywhere 3 have their own rules below.
    sensitivity = 0.5,
    accel_profile = "adaptive",
    touchpad = {
      natural_scroll = true,
      -- Overall two-finger scroll multiplier (the touchpad's scroll curve below
      -- scales on top of it). Lower it if scrolling still feels too fast.
      scroll_factor = 0.12,
    },
  },
})

-- Logitech MX Anywhere 3: slower than the global 0.5 for precise clicking
-- (flat profile: speed = sensitivity + 1, so 0.0 is ~1/3 slower than 0.5).
-- The touchpad keeps the global sensitivity above.
hl.device({ name = "logitech-mx-anywhere-3", sensitivity = 0.0, accel_profile = "flat" })

-- Touchpad (ELAN, 31 units/mm => 310 units per cm of finger travel): custom speed
-- curve, shaped like a macOS trackpad. libinput's one-knob adaptive curve cannot
-- be slow enough for fine adjustment without also slowing long swipes; a custom
-- curve has a flat, predictable slow region and a steep fast region.
--
-- Format: "custom <step> <f0> <f1> ...": input speed i*step (units/ms, i.e.
-- i*3.2 cm/s of finger speed) maps to output speed fi px/ms; the factor fi/i is
-- interpolated between points and extrapolated past the last one. 1x = 310 px
-- per cm of finger travel (1 mm = 31 px).
--   <=3 cm/s 0.30x   6.5 cm/s 0.40x  10 cm/s 0.58x  13 cm/s 0.80x  16 cm/s 1.05x
--   19 cm/s 1.30x   23 cm/s 1.52x  26 cm/s 1.72x  32 cm/s 2.05x  39 cm/s 2.30x
--   52 cm/s 2.6x    65 cm/s 2.8x
-- Tuning (Hyprland reloads this file on save):
--   fine adjustment still drifty -> lower the first 3 numbers after 0
--   long swipes too slow / fast  -> raise / lower the last 4 numbers
-- sensitivity has no effect on a custom curve.
--
-- Two-finger scrolling gets its own curve (same units), multiplied by the
-- global scroll_factor (0.12). Relative to the original constant speed at
-- scroll_factor 0.2:
--   <=3 cm/s 0.16x  6.5 cm/s 0.21x  10 cm/s 0.31x  13 cm/s 0.65x  16 cm/s 1.05x
--   19 cm/s 1.3x   26 cm/s 1.6x   32 cm/s 1.9x   39 cm/s 2.1x   52 cm/s 2.5x   65 cm/s 2.7x
--   slow scrolling still too fast -> lower the first 3 numbers after 0
--   fast flicks too weak / strong -> raise / lower the last 4 numbers
hl.device({
  name = "ven_04f3:00-04f3:328f-touchpad",
  sensitivity = 0.0,
  accel_profile = "custom 1 0 0.30 0.80 1.74 3.20 5.25 7.80 10.64 13.76 17.10 20.50 23.98 27.60",
  scroll_points = "1 0 0.16 0.42 0.93 2.60 5.25 7.80 10.20 12.80 15.60 18.70 22.00 25.60",
})

-- Keyboard layout and options.
-- See https://wiki.hypr.land/Configuring/Basics/Variables/#input
-- hl.config({
--   input = {
--     -- Use multiple keyboard layouts and switch between them with Left Alt + Right Alt.
--     kb_layout = "us,dk,eu",
--     kb_options = "omarchy:shift_caps_compose,grp:alts_toggle",
--
--     -- Use a specific keyboard variant if needed (e.g. intl for international keyboards).
--     kb_variant = "intl",
--
--     -- Change speed of keyboard repeat.
--     repeat_rate = 40,
--     repeat_delay = 250,
--
--     -- Start with numlock on by default.
--     numlock_by_default = true,
--
--     -- Increase sensitivity for mouse/trackpad (default: 0).
--     sensitivity = 0.35,
--
--     -- Turn off mouse acceleration (default: adaptive).
--     accel_profile = "flat",
--
--     touchpad = {
--       -- Use natural (inverse) scrolling.
--       natural_scroll = true,
--
--       -- Use two-finger clicks for right-click instead of lower-right corner.
--       clickfinger_behavior = true,
--
--       -- Control the speed of your scrolling.
--       scroll_factor = 0.4,
--
--       -- Enable the touchpad while typing.
--       disable_while_typing = false,
--
--       -- Left-click-and-drag with three fingers.
--       drag_3fg = 1,
--     },
--   },
-- })

-- App-specific touchpad scroll speeds.
-- o.window("(Alacritty|kitty)", { scroll_touchpad = 1.5 })
-- o.window("foot", { scroll_touchpad = 2.0 })
-- o.window("com.mitchellh.ghostty", { scroll_touchpad = 0.2 })

-- ─── macOS-style touchpad gestures ────────────────────────────────────────
-- Docs: https://wiki.hypr.land/configuring/core/binds/gestures/

-- macOS Spaces: swipe left/right with three fingers to switch workspace,
-- with the 1:1 "content follows fingers" slide animation.
--
-- Responsiveness tuning (defaults: distance 300, cancel_ratio 0.5, min_speed 30):
-- commit after a shorter drag (~80px) and let lighter flicks count, like macOS.
-- Swiping past the last workspace creates a new one (workspace_swipe_create_new).
hl.config({
  gestures = {
    workspace_swipe_distance = 200,
    workspace_swipe_cancel_ratio = 0.4,
    workspace_swipe_min_speed_to_force = 15,
  },
})
local function open_apps_launcher()
  hl.exec_cmd("omarchy-shell omarchy.dock apps")
end

-- Three-finger swipe up: Exposé-style overview of every window on the CURRENT
-- workspace (hyprswitch, same daemon as Super+Tab). Arrows/Tab move the
-- selection, Enter or a click focuses it, Esc cancels.
local HYPRSWITCH = (os.getenv("HOME") or "") .. "/.local/bin/hyprswitch"
local OVERVIEW_SUBMAP = "window-overview"

local function open_window_overview()
  hl.exec_cmd(HYPRSWITCH .. " gui --submap " .. OVERVIEW_SUBMAP .. " --ignore-workspaces --filter-current-workspace --max-switch-offset 0")
end

hl.define_submap(OVERVIEW_SUBMAP, function()
  hl.bind("escape", hl.dsp.exec_cmd(HYPRSWITCH .. " close --kill"), { description = "Window overview: cancel" })
  hl.bind("return", hl.dsp.exec_cmd(HYPRSWITCH .. " close"), { description = "Window overview: focus selected" })
  hl.bind("right", hl.dsp.exec_cmd(HYPRSWITCH .. " dispatch"), { description = "Window overview: next" })
  hl.bind("down", hl.dsp.exec_cmd(HYPRSWITCH .. " dispatch"), { description = "Window overview: next" })
  hl.bind("TAB", hl.dsp.exec_cmd(HYPRSWITCH .. " dispatch"), { description = "Window overview: next" })
  hl.bind("left", hl.dsp.exec_cmd(HYPRSWITCH .. " dispatch -r"), { description = "Window overview: previous" })
  hl.bind("up", hl.dsp.exec_cmd(HYPRSWITCH .. " dispatch -r"), { description = "Window overview: previous" })
  hl.bind("SHIFT + TAB", hl.dsp.exec_cmd(HYPRSWITCH .. " dispatch -r"), { description = "Window overview: previous" })
  -- Safety net: Esc leaves this keymap should the daemon ever be gone. Keep it last.
  hl.bind("escape", hl.dsp.submap("reset"), { description = "Window overview: leave keymap" })
end)

-- Three-finger left/right switches workspace; four-finger down opens the Apps launcher.
local function enable_swipe_gestures()
  hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
  hl.gesture({ fingers = 4, direction = "down", action = open_apps_launcher })
  hl.gesture({ fingers = 3, direction = "up", action = open_window_overview })
end

local function disable_swipe_gestures()
  hl.gesture({ fingers = 3, direction = "horizontal", action = "unset" })
  hl.gesture({ fingers = 4, direction = "down", action = "unset" })
  hl.gesture({ fingers = 3, direction = "up", action = "unset" })
end

local apps_layers = #(hl.get_layers({ namespace = "omarchy-dock-apps" }) or {})
if apps_layers == 0 then
  enable_swipe_gestures()
end

-- Block these gestures while the fullscreen Apps launcher is open.
hl.on("layer.opened", function(layer)
  if layer.namespace == "omarchy-dock-apps" then
    apps_layers = apps_layers + 1
    if apps_layers == 1 then
      disable_swipe_gestures()
    end
  end
end)

hl.on("layer.closed", function(layer)
  if layer.namespace == "omarchy-dock-apps" and apps_layers > 0 then
    apps_layers = apps_layers - 1
    if apps_layers == 0 then
      enable_swipe_gestures()
    end
  end
end)
