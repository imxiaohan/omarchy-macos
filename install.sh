#!/usr/bin/env bash
# omarchy-super-tab-switcher -- one-shot installer / updater / uninstaller.
#
#   ./install.sh              install or update (binary from GitHub Releases, module, keybinds)
#   ./install.sh --build      same, but compile the patched hyprswitch from source
#   ./install.sh --no-binary  leave ~/.local/bin/hyprswitch alone (e.g. you built it yourself)
#   ./install.sh --force-css  also overwrite an existing ~/.config/hyprswitch/style.css
#   ./install.sh --uninstall  remove the keybinds and module (keeps the binary and CSS)
#   ./install.sh --purge      --uninstall and also delete the binary, CSS and daemon state
#
# Safe to re-run. Omarchy only (Hyprland 0.57.x).
set -euo pipefail

REPO_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
MODULE_SRC="$REPO_DIR/hypr/super-tab-switcher.lua"
PATCH="$REPO_DIR/hyprswitch/hyprswitch-v6.1.1-hyprland-0.57.patch"
CSS_SRC="$REPO_DIR/hyprswitch/style.css"

HYPR_DIR="$HOME/.config/hypr"
HYPRLAND_LUA="$HYPR_DIR/hyprland.lua"
MODULE_DST="$HYPR_DIR/super-tab-switcher.lua"
REQUIRE_LINE='require("hypr.super-tab-switcher")'
CSS_DST="$HOME/.config/hyprswitch/style.css"
BIN="$HOME/.local/bin/hyprswitch"
UPSTREAM_TAG="v6.1.1"
RELEASE_URL="https://github.com/imxiaohan/omarchy-super-tab-switcher/releases/latest/download/hyprswitch"

DO_BINARY=1 DO_BUILD=0 FORCE_CSS=0 MODE=install
for arg in "$@"; do
  case "$arg" in
    --build) DO_BUILD=1 ;;
    --no-binary) DO_BINARY=0 ;;
    --force-css) FORCE_CSS=1 ;;
    --uninstall) MODE=uninstall ;;
    --purge) MODE=purge ;;
    -h|--help) sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown option: $arg (try --help)" >&2; exit 2 ;;
  esac
done

say()  { printf '\033[1m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mwarning:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }
need() { command -v "$1" >/dev/null 2>&1 || die "missing '$1' -- try: omarchy pkg add $2"; }

# ----------------------------------------------------------------------------- uninstall

remove_require_line() {
  [[ -f $HYPRLAND_LUA ]] || return 0
  if grep -qF "$REQUIRE_LINE" "$HYPRLAND_LUA"; then
    cp -p "$HYPRLAND_LUA" "$HYPRLAND_LUA.bak.$(date +%s)"
    sed -i '\#require("hypr.super-tab-switcher")#d' "$HYPRLAND_LUA"
    say "removed the require line from hyprland.lua"
  fi
}

stop_daemon() {
  if pgrep -x hyprswitch >/dev/null; then
    pkill -x hyprswitch || true
    for _ in $(seq 1 30); do pgrep -x hyprswitch >/dev/null || break; sleep 0.1; done
    pkill -9 -x hyprswitch 2>/dev/null || true
    say "daemon stopped"
  fi
}

if [[ $MODE == uninstall || $MODE == purge ]]; then
  remove_require_line
  rm -f "$MODULE_DST"
  stop_daemon
  if [[ $MODE == purge ]]; then
    rm -f "$BIN" "$CSS_DST"
    rmdir "$HOME/.config/hyprswitch" 2>/dev/null || true
    say "removed $BIN and $CSS_DST"
  fi
  hyprctl reload >/dev/null && say "hyprctl reload ok"
  echo "Super+Tab is back to Omarchy's default (next workspace) after the reload."
  exit 0
fi

# ----------------------------------------------------------------------------- preflight

[[ -d $HOME/.config/omarchy ]] || die "this is for Omarchy; ~/.config/omarchy not found"
need jq jq
need curl curl
need git git

HYPR_TAG=$(hyprctl version -j | jq -r '.tag // ""')
HYPR_VER=${HYPR_TAG#v}
HYPR_MAJOR=${HYPR_VER%%.*}; HYPR_MINOR=${HYPR_VER#*.}; HYPR_MINOR=${HYPR_MINOR%%.*}
if [[ -z $HYPR_VER ]]; then
  warn "could not read the Hyprland version; continuing"
elif (( HYPR_MAJOR == 0 && HYPR_MINOR < 57 )); then
  die "Hyprland $HYPR_VER detected: the patched hyprswitch 6.1.1 here targets 0.57.x. On 0.56.x check out the 0.56 tag of this repo instead"
fi
say "Hyprland $HYPR_VER, Omarchy detected"

# ----------------------------------------------------------------------------- binary

build_binary() {
  need cargo rust
  need pkgconf base-devel
  for p in gtk4 gtk4-layer-shell; do
    pacman -Q "$p" >/dev/null 2>&1 || die "missing package '$p' -- try: omarchy pkg add $p"
  done
  local src
  src=$(mktemp -d /tmp/hyprswitch-build.XXXXXX)
  say "cloning upstream hyprswitch $UPSTREAM_TAG and applying the patch"
  git clone -q --branch "$UPSTREAM_TAG" --depth 1 https://github.com/egnrse/hyprswitch "$src"
  git -C "$src" apply "$PATCH"
  (cd "$src" && cargo build --release --locked)
  install -Dm755 "$src/target/release/hyprswitch" "$BIN"
  rm -rf "$src"
}

download_binary() {
  local arch tmp
  arch=$(uname -m)
  [[ $arch == x86_64 ]] || return 1
  tmp=$(mktemp /tmp/hyprswitch.XXXXXX)
  say "downloading the prebuilt binary from GitHub Releases"
  curl -fsSL --retry 3 -o "$tmp" "$RELEASE_URL" || { rm -f "$tmp"; return 1; }
  chmod +x "$tmp"
  # A release older than the current patch set (e.g. the 0.56-era 5.0.0 build) is
  # of no use here: fall through to building from source.
  [[ $("$tmp" --version 2>/dev/null) == *"6.1.1"* ]] || { rm -f "$tmp"; return 1; }
  install -Dm755 "$tmp" "$BIN"
  rm -f "$tmp"
}

BINARY_CHANGED=0
if (( DO_BINARY )); then
  BEFORE=$(md5sum "$BIN" 2>/dev/null | cut -d' ' -f1 || true)
  if (( DO_BUILD )); then
    build_binary
  elif ! download_binary; then
    warn "no prebuilt binary for this machine -- building from source (needs rust + gtk4)"
    build_binary
  fi
  AFTER=$(md5sum "$BIN" | cut -d' ' -f1)
  [[ $BEFORE == "$AFTER" ]] || BINARY_CHANGED=1
  say "binary: $BIN ($(du -h "$BIN" | cut -f1), md5 $(md5sum "$BIN" | cut -c1-8))"
fi
[[ -x $BIN ]] || die "$BIN is missing -- run without --no-binary, or with --build"

# ----------------------------------------------------------------------------- files

say "installing the Lua module"
install -Dm644 "$MODULE_SRC" "$MODULE_DST"

if [[ -f $CSS_DST && $FORCE_CSS == 0 ]] && ! cmp -s "$CSS_SRC" "$CSS_DST"; then
  say "keeping your edited $CSS_DST (use --force-css to take the packaged one)"
else
  install -Dm644 "$CSS_SRC" "$CSS_DST"
fi

# ----------------------------------------------------------------------------- wiring

if [[ ! -f $HYPRLAND_LUA ]]; then
  die "$HYPRLAND_LUA not found -- is this an Omarchy 0.56+ (Lua config) install?"
fi
if grep -qF "$REQUIRE_LINE" "$HYPRLAND_LUA"; then
  say "hyprland.lua already loads the module"
else
  cp -p "$HYPRLAND_LUA" "$HYPRLAND_LUA.bak.$(date +%s)"
  # Load it after every other hypr.* module so this module's rebinds win.
  if grep -qE '^require\(' "$HYPRLAND_LUA"; then
    n=$(grep -nE '^require\(' "$HYPRLAND_LUA" | tail -1 | cut -d: -f1)
    sed -i "${n}a\\
$REQUIRE_LINE" "$HYPRLAND_LUA"
  else
    echo "$REQUIRE_LINE" >> "$HYPRLAND_LUA"
  fi
  say "added '$REQUIRE_LINE' to hyprland.lua (backup kept next to it)"
fi

# ----------------------------------------------------------------------------- daemon + reload

say "reloading Hyprland"
hyprctl reload >/dev/null
ERRORS=$(hyprctl configerrors)
[[ -z $ERRORS ]] || warn "hyprctl configerrors: $ERRORS"

if pgrep -x hyprswitch >/dev/null && [[ $BINARY_CHANGED == 1 ]]; then
  stop_daemon
fi
if ! pgrep -x hyprswitch >/dev/null; then
  # Hyprland 0.56 has no `hyprctl dispatch exec`; hl.exec_cmd runs the command asynchronously.
  hyprctl eval "hl.exec_cmd(\"$BIN init --show-title --custom-css $CSS_DST &\")" >/dev/null
  for _ in $(seq 1 30); do pgrep -x hyprswitch >/dev/null && break; sleep 0.1; done
  say "daemon started (pid $(pgrep -x hyprswitch | head -1 || echo '?'))"
else
  say "daemon already running (pid $(pgrep -x hyprswitch | head -1))"
fi

# ----------------------------------------------------------------------------- verify

BINDS_OK=1
hyprctl binds -j | jq -e --arg sm "super-tab-switcher" '
  ([.[] | select(.submap == "" and .key == "TAB" and .modmask == 64)] | length == 1) and
  ([.[] | select(.submap == $sm)] | length == 7) and
  ([.[] | select(.submap == "" and (.key == "SUPER_L" or .key == "SUPER_R") and .release)] | length == 2)
' >/dev/null 2>&1 || BINDS_OK=0
if (( BINDS_OK )); then
  say "verified: Super+Tab, the switcher submap (7 binds) and the Super-release confirm binds are in place"
else
  warn "expected binds not found in 'hyprctl binds' -- check: hyprctl configerrors, and that $MODULE_DST loaded"
fi

cat <<EOF

Done. Try it:
  • tap Super+Tab and let go      -> switches to the next window
  • hold Super, tap Tab / Shift+Tab -> browse forward / back, release Super to confirm
  • Esc                           -> cancel
Notes:
  • Omarchy's \`omarchy refresh hyprland\` resets hyprland.lua; re-run this script afterwards.
  • The switcher strip is styled by $CSS_DST (yours to edit; updates keep it).
EOF
