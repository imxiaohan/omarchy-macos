#!/usr/bin/env bash
# omarchy-macos -- install, inspect, capture or remove this Omarchy setup.
# Everything the setup needs is in this repository.
#
#   ./install.sh                install or update everything: config, plugins, hyprswitch, reload
#   ./install.sh --build        ... and compile the patched hyprswitch instead of downloading it
#   ./install.sh --no-binary    leave ~/.local/bin/hyprswitch alone (you built it yourself)
#   ./install.sh --no-reload    files only: no Hyprland reload, no daemon start, no service restart
#   ./install.sh --force-css    also overwrite an edited ~/.config/hyprswitch/style.css
#   ./install.sh status         compare the repository with this machine; changes nothing (exit 1 on drift)
#   ./install.sh status --diff  ... and print the differences
#   ./install.sh capture        copy the machine's versions of the managed files back into the repository
#   ./install.sh --uninstall    remove what this setup adds; Omarchy's defaults come back
#   ./install.sh --purge        --uninstall, and also delete the binary, CSS, xkb, fcitx5 (incl. your
#                               input-method profile), branding, backgrounds and the hook
#
# Safe to re-run. Omarchy only (Hyprland 0.57.x).
set -euo pipefail

say()  { printf '\033[1m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mwarning:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }
need() { command -v "$1" >/dev/null 2>&1 || die "missing '$1' -- try: omarchy pkg add $2"; }

REPO_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

MODE=install DO_BINARY=1 DO_BUILD=0 DO_RELOAD=1 FORCE_CSS=0 SHOW_DIFF=0
for arg in "$@"; do
  case "$arg" in
    --build) DO_BUILD=1 ;;
    --no-binary) DO_BINARY=0 ;;
    --no-reload) DO_RELOAD=0 ;;
    --force-css) FORCE_CSS=1 ;;
    --diff) SHOW_DIFF=1 ;;
    status|capture|--uninstall|--purge) MODE=${arg#--} ;;
    -h|--help) sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) die "unknown option: $arg (try --help)" ;;
  esac
done

# ----------------------------------------------------------------------------- paths

HYPR_DIR="$HOME/.config/hypr"
BIN="$HOME/.local/bin/hyprswitch"
CSS_SRC="$REPO_DIR/hyprswitch/style.css"
CSS_DST="$HOME/.config/hyprswitch/style.css"
PATCH="$REPO_DIR/hyprswitch/hyprswitch-v6.1.1-hyprland-0.57.patch"
UPSTREAM_TAG="v6.1.1"
RELEASE_URL="https://github.com/imxiaohan/omarchy-macos/releases/latest/download/hyprswitch"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy-macos"

# Files copied from the repository onto the machine: <repository path>|<path under $HOME>.
# Omarchy rewrites some of these itself (shell.json through `omarchy bar ...`, input.lua and
# looknfeel.lua through its toggles), which would break a symlink, so they are copied and
# `capture` brings the machine's edits back. `omarchy refresh hyprland` resets hyprland.lua,
# bindings, input, looknfeel, monitors and autostart; a later `./install.sh` restores them.
managed_files() {
  cat <<'EOF'
hypr/hyprland.lua|.config/hypr/hyprland.lua
hypr/bindings.lua|.config/hypr/bindings.lua
hypr/input.lua|.config/hypr/input.lua
hypr/monitors.lua|.config/hypr/monitors.lua
hypr/looknfeel.lua|.config/hypr/looknfeel.lua
hypr/autostart.lua|.config/hypr/autostart.lua
hypr/macos-keys.lua|.config/hypr/macos-keys.lua
hypr/super-tab-switcher.lua|.config/hypr/super-tab-switcher.lua
hypr/hyprsunset.conf|.config/hypr/hyprsunset.conf
hypr/xdph.conf|.config/hypr/xdph.conf
omarchy/shell.json|.config/omarchy/shell.json
omarchy/shell.toml|.config/omarchy/shell.toml
omarchy/hooks/theme-set.d/10-owe-sync|.config/omarchy/hooks/theme-set.d/10-owe-sync
omarchy/branding/about.txt|.config/omarchy/branding/about.txt
omarchy/branding/screensaver.txt|.config/omarchy/branding/screensaver.txt
omarchy/backgrounds/Ethereal/unsplash-1531366936337-aurora-lake.jpg|.config/omarchy/backgrounds/Ethereal/unsplash-1531366936337-aurora-lake.jpg
xkb/rules/evdev|.config/xkb/rules/evdev
xkb/symbols/custom|.config/xkb/symbols/custom
fcitx5/config|.config/fcitx5/config
fcitx5/profile|.config/fcitx5/profile
fcitx5/conf/chttrans.conf|.config/fcitx5/conf/chttrans.conf
fcitx5/conf/classicui.conf|.config/fcitx5/conf/classicui.conf
fcitx5/conf/notifications.conf|.config/fcitx5/conf/notifications.conf
fcitx5/conf/pinyin.conf|.config/fcitx5/conf/pinyin.conf
fcitx5/conf/punctuation.conf|.config/fcitx5/conf/punctuation.conf
fcitx5/rime/default.custom.yaml|.local/share/fcitx5/rime/default.custom.yaml
hyprswitch/style.css|.config/hyprswitch/style.css
EOF
}

# Shell plugins are linked instead of copied: the shell only reads them, and a file saved in
# this checkout reloads in the running shell at once.
PLUGIN_IDS=(tango.dock tango.power)

CHANGED_FILES=()   # repository paths written by this run
PLUGINS_CHANGED=0 BINARY_CHANGED=0
BACKUP_DIR=""

changed_under() { local s; for s in ${CHANGED_FILES[@]+"${CHANGED_FILES[@]}"}; do [[ $s == "$1"* ]] && return 0; done; return 1; }

hyprland_running() { pgrep -x Hyprland >/dev/null 2>&1; }

# ----------------------------------------------------------------------------- uninstall

plugin_link() { echo "$HOME/.config/omarchy/plugins/$1"; }

is_our_link() { [[ -L $1 && $(readlink -f "$1") == "$REPO_DIR/omarchy/plugins/$2" ]]; }

remove_plugin_links() {
  local id link
  for id in "${PLUGIN_IDS[@]}"; do
    link=$(plugin_link "$id")
    if is_our_link "$link" "$id"; then
      rm "$link"; say "removed the $id link"
    elif [[ -e $link || -L $link ]]; then
      warn "left ~/.config/omarchy/plugins/$id alone: it is not a link into this repository"
    fi
  done
}

stop_daemon() {
  pgrep -x hyprswitch >/dev/null || return 0
  pkill -x hyprswitch || true
  for _ in $(seq 1 30); do pgrep -x hyprswitch >/dev/null || break; sleep 0.1; done
  pkill -9 -x hyprswitch 2>/dev/null || true
  say "daemon stopped"
}

cmd_uninstall() {
  local purge=0 src dst
  [[ $MODE == purge ]] && purge=1
  remove_plugin_links
  if (( DO_RELOAD )); then stop_daemon; else say "skipped (--no-reload): daemon left running"; fi
  rm -f "$HYPR_DIR/macos-keys.lua" "$HYPR_DIR/super-tab-switcher.lua"
  if (( DO_RELOAD )); then
    omarchy refresh hyprland && say "Omarchy's default Hyprland config restored" || warn "omarchy refresh hyprland failed"
    omarchy refresh shell && say "Omarchy's default bar and dock restored" || warn "omarchy refresh shell failed"
    omarchy display text size reset && say "Omarchy's default text size restored" || warn "omarchy display text size reset failed"
  else
    say "skipped (--no-reload): omarchy refresh hyprland; omarchy refresh shell; omarchy display text size reset"
  fi
  if (( ! purge )); then
    cat <<EOF

Uninstalled. Kept: the hyprswitch binary and CSS, the xkb and fcitx5 files, branding,
backgrounds and the theme-set hook. --purge removes those too.
EOF
    return 0
  fi
  while IFS='|' read -r src dst; do
    case $dst in .config/hypr/*) continue ;; esac   # Omarchy's refresh has just reset these
    rm -f "$HOME/$dst"
  done < <(managed_files)
  rm -f "$BIN" "$CSS_DST"
  rmdir "$HOME/.config/hyprswitch" "$HOME/.config/xkb/rules" "$HOME/.config/xkb/symbols" "$HOME/.config/xkb" 2>/dev/null || true
  rm -rf "$STATE_DIR"
  say "purged: binary, CSS, xkb, fcitx5 config and profile, rime patch, branding, background, hook"
  (( DO_RELOAD )) && { omarchy restart xcompose || warn "fcitx5 was not restarted: run omarchy restart xcompose"; }
  if (( DO_RELOAD )); then echo "Super+Tab is Omarchy's default (next workspace) again after the reload."; fi
}

# ----------------------------------------------------------------------------- status / capture

binary_version() { "$1" --version 2>&1 || true; }   # hyprswitch prints its version on stderr

binary_state() {
  local v
  if [[ ! -x $BIN ]]; then echo "missing"; return; fi
  v=$(binary_version "$BIN")
  [[ $v == *"6.1.1"* ]] && echo "ok" || echo "other"
}

cmd_status() {
  local src dst state drift=0 id link target
  printf '%-9s %s\n' STATE FILE
  while IFS='|' read -r src dst; do
    [[ -f $REPO_DIR/$src ]] || { printf '%-9s %s\n' NO-REPO "$src"; drift=1; continue; }
    if [[ ! -e $HOME/$dst ]]; then state=missing; drift=1
    elif cmp -s "$REPO_DIR/$src" "$HOME/$dst"; then state=same
    else state=DIFFERS; drift=1; fi
    printf '%-9s %s\n' "$state" "$dst"
    if [[ $state == DIFFERS && $SHOW_DIFF == 1 ]]; then
      diff -u --label "repository/$src" --label "~/$dst" "$REPO_DIR/$src" "$HOME/$dst" || true
    fi
  done < <(managed_files)
  for id in "${PLUGIN_IDS[@]}"; do
    link=$(plugin_link "$id"); target="$REPO_DIR/omarchy/plugins/$id"
    if is_our_link "$link" "$id"; then printf '%-9s %s -> %s\n' linked "${link#"$HOME"/}" "$target"
    else printf '%-9s %s\n' NOT-LINKED "${link#"$HOME"/}"; drift=1; fi
  done
  state=$(binary_state)
  printf '%-9s %s\n' "$state" "${BIN#"$HOME"/}"
  [[ $state == ok ]] || drift=1
  if pgrep -x hyprswitch >/dev/null; then echo "daemon    running (pid $(pgrep -x hyprswitch | head -1))"
  else echo "daemon    not running"; fi
  if (( drift )); then
    echo
    echo "Drift: the machine and the repository differ. \`./install.sh\` pushes the repository onto"
    echo "the machine (a differing file is backed up first); \`./install.sh capture\` pulls the"
    echo "machine's versions back into the repository. style.css is yours to edit: install keeps"
    echo "an edited one unless given --force-css."
  fi
  return $drift
}

cmd_capture() {
  local src dst n=0
  while IFS='|' read -r src dst; do
    if [[ ! -f $HOME/$dst ]]; then warn "not on this machine, skipped: ~/$dst"; continue; fi
    if [[ -f $REPO_DIR/$src ]] && cmp -s "$HOME/$dst" "$REPO_DIR/$src"; then continue; fi
    mkdir -p "$REPO_DIR/$(dirname "$src")"
    cp -a "$HOME/$dst" "$REPO_DIR/$src"
    say "captured ~/$dst -> $src"; n=$((n + 1))
  done < <(managed_files)
  if (( n == 0 )); then say "nothing to capture: the repository already matches this machine"
  else say "$n file(s) copied into the repository; review with: git -C \"$REPO_DIR\" diff"; fi
}

# ----------------------------------------------------------------------------- install: files

backup() {  # backup <path under $HOME>
  [[ -n $BACKUP_DIR ]] || BACKUP_DIR="$STATE_DIR/backups/$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$BACKUP_DIR/$(dirname "$1")"
  cp -a "$HOME/$1" "$BACKUP_DIR/$1"
}

install_files() {
  local src dst
  while IFS='|' read -r src dst; do
    [[ -f $REPO_DIR/$src ]] || die "missing in the repository: $src"
    if [[ $src == hyprswitch/style.css && $FORCE_CSS == 0 && -f $HOME/$dst ]] && ! cmp -s "$REPO_DIR/$src" "$HOME/$dst"; then
      say "keeping your edited ~/$dst (use --force-css to take the packaged one)"
      continue
    fi
    if [[ -f $HOME/$dst ]] && cmp -s "$REPO_DIR/$src" "$HOME/$dst"; then continue; fi
    if [[ -f $HOME/$dst ]]; then backup "$dst"; say "updated ~/$dst (previous version: $BACKUP_DIR/$dst)"
    else say "installed ~/$dst"; fi
    if [[ -x $REPO_DIR/$src ]]; then install -D -m755 "$REPO_DIR/$src" "$HOME/$dst"
    else install -D -m644 "$REPO_DIR/$src" "$HOME/$dst"; fi
    CHANGED_FILES+=("$src")
  done < <(managed_files)
}

link_plugins() {
  local id link target
  for id in "${PLUGIN_IDS[@]}"; do
    target="$REPO_DIR/omarchy/plugins/$id"
    [[ -d $target ]] || die "missing in the repository: omarchy/plugins/$id"
    link=$(plugin_link "$id")
    if is_our_link "$link" "$id"; then continue; fi
    if [[ -e $link || -L $link ]]; then
      backup ".config/omarchy/plugins/$id"
      rm -rf "$link"
      say "replaced ~/.config/omarchy/plugins/$id (previous copy: $BACKUP_DIR/.config/omarchy/plugins/$id)"
    else
      say "linked ~/.config/omarchy/plugins/$id -> $target"
    fi
    ln -s "$target" "$link"
    PLUGINS_CHANGED=1
  done
}

# ----------------------------------------------------------------------------- install: binary

build_binary() {
  need cargo rust
  need pkgconf base-devel
  local p src
  for p in gtk4 gtk4-layer-shell; do
    pacman -Q "$p" >/dev/null 2>&1 || die "missing package '$p' -- try: omarchy pkg add $p"
  done
  src=$(mktemp -d /tmp/hyprswitch-build.XXXXXX)
  say "cloning upstream hyprswitch $UPSTREAM_TAG and applying the patch"
  git clone -q --branch "$UPSTREAM_TAG" --depth 1 https://github.com/egnrse/hyprswitch "$src"
  git -C "$src" apply "$PATCH"
  (cd "$src" && cargo build --release --locked)
  install -Dm755 "$src/target/release/hyprswitch" "$BIN"
  rm -rf "$src"
}

STAGED=""
download_binary() {
  local arch tmp
  arch=$(uname -m)
  [[ $arch == x86_64 ]] || return 1
  tmp=$(mktemp /tmp/hyprswitch.XXXXXX)
  say "downloading the prebuilt binary from GitHub Releases"
  curl -fsSL --retry 3 -o "$tmp" "$RELEASE_URL" || { rm -f "$tmp"; return 1; }
  chmod +x "$tmp"
  # A release built from another patch set (or another hyprswitch version) is of no use here.
  [[ $(binary_version "$tmp") == *"6.1.1"* ]] || { rm -f "$tmp"; return 1; }
  STAGED=$tmp
}

# Keep the binary being replaced next to the config backups.
backup_binary() { [[ -f $BIN ]] || return 0; backup ".local/bin/hyprswitch"; }

install_binary() {
  local before after patch_hash recorded installed
  patch_hash=$(sha256sum "$PATCH" | cut -c1-16)
  recorded=$(cat "$STATE_DIR/binary" 2>/dev/null || true)
  installed=$(binary_version "$BIN")
  before=$(md5sum "$BIN" 2>/dev/null | cut -d' ' -f1 || true)
  if (( DO_BUILD )); then
    backup_binary; build_binary
  elif [[ $installed == *6.1.1* && $recorded == "$patch_hash" ]]; then
    say "binary up to date: $BIN (hyprswitch 6.1.1, patch $patch_hash)"
    return
  elif download_binary; then
    backup_binary; install -Dm755 "$STAGED" "$BIN"; rm -f "$STAGED"
  elif [[ $installed == *6.1.1* ]]; then
    warn "no prebuilt binary for the current patch -- keeping the installed 6.1.1 (run with --build to compile it)"
    return
  else
    warn "no prebuilt binary for this machine -- building from source (needs rust + gtk4)"
    backup_binary; build_binary
  fi
  mkdir -p "$STATE_DIR"; echo "$patch_hash" > "$STATE_DIR/binary"
  after=$(md5sum "$BIN" | cut -d' ' -f1)
  [[ $before == "$after" ]] || BINARY_CHANGED=1
  say "binary: $BIN ($(du -h "$BIN" | cut -f1), md5 $(md5sum "$BIN" | cut -c1-8))"
}

# ----------------------------------------------------------------------------- install: apply

apply_changes() {
  local p id errors binds_ok=1
  if (( ! DO_RELOAD )) || ! hyprland_running; then
    say "no reload: $([[ $DO_RELOAD == 1 ]] && echo 'Hyprland is not running' || echo '--no-reload given'). Log in again (or run: hyprctl reload; omarchy restart shell; omarchy restart xcompose) to apply."
    return
  fi
  if changed_under hypr/; then
    say "reloading Hyprland"
    hyprctl reload >/dev/null
    errors=$(hyprctl configerrors)
    [[ -z $errors ]] || warn "hyprctl configerrors: $errors"
  fi
  if pgrep -x hyprswitch >/dev/null && { (( BINARY_CHANGED )) || changed_under hyprswitch/style.css; }; then stop_daemon; fi
  if [[ -x $BIN ]] && ! pgrep -x hyprswitch >/dev/null; then
    # Hyprland 0.56+ has no `hyprctl dispatch exec`; hl.exec_cmd runs the command asynchronously.
    hyprctl eval "hl.exec_cmd(\"$BIN init --show-title --custom-css $CSS_DST &\")" >/dev/null
    for _ in $(seq 1 30); do pgrep -x hyprswitch >/dev/null && break; sleep 0.1; done
    say "daemon started (pid $(pgrep -x hyprswitch | head -1 || echo '?'))"
  elif pgrep -x hyprswitch >/dev/null; then
    say "daemon already running (pid $(pgrep -x hyprswitch | head -1))"
  fi
  if (( PLUGINS_CHANGED )); then
    omarchy-shell shell reloadPlugins >/dev/null 2>&1 || warn "could not ask the shell to reload its plugins -- run: omarchy restart shell"
  fi
  if changed_under omarchy/shell.toml; then
    say "shell.toml changed: omarchy restart shell applies it if the shell has not picked it up"
  fi
  if changed_under fcitx5/; then
    omarchy restart xcompose && say "fcitx5 restarted" || warn "fcitx5 was not restarted: run omarchy restart xcompose"
  fi
  if changed_under xkb/; then say "xkb rules changed; if Caps Lock does not toggle CJK yet, log in again"; fi
  if changed_under hypr/hyprsunset.conf; then say "hyprsunset.conf changed: omarchy restart hyprsunset applies it"; fi
  if changed_under hypr/xdph.conf; then say "xdph.conf applies at next login"; fi

  hyprctl binds -j | jq -e --arg sm "super-tab-switcher" '
    ([.[] | select(.submap == "" and .key == "TAB" and .modmask == 64)] | length == 1) and
    ([.[] | select(.submap == $sm)] | length == 7) and
    ([.[] | select(.submap == "" and (.key == "SUPER_L" or .key == "SUPER_R") and .release)] | length == 2)
  ' >/dev/null 2>&1 || binds_ok=0
  if (( binds_ok )); then
    say "verified: Super+Tab, the switcher submap (7 binds) and the Super-release confirm binds are in place"
  else
    warn "expected binds not found in 'hyprctl binds' -- check: hyprctl configerrors, and that $HYPR_DIR/super-tab-switcher.lua loaded"
  fi
  for id in "${PLUGIN_IDS[@]}"; do
    p=${id#*.}
    omarchy plugin list 2>/dev/null | grep -qE "^$id[[:space:]]+enabled" || warn "the shell does not list $id as enabled -- run: omarchy restart shell"
  done
}

# ----------------------------------------------------------------------------- main

case $MODE in
  status) cmd_status && exit 0 || exit 1 ;;
  capture) cmd_capture; exit 0 ;;
  uninstall|purge) cmd_uninstall; exit 0 ;;
esac

[[ -d $HOME/.config/omarchy ]] || die "this is for Omarchy; ~/.config/omarchy not found"
need jq jq
need curl curl
need git git

HYPR_TAG=$(hyprctl version -j 2>/dev/null | jq -r '.tag // ""' || true)
HYPR_VER=${HYPR_TAG#v}
HYPR_MAJOR=${HYPR_VER%%.*}; HYPR_MINOR=${HYPR_VER#*.}; HYPR_MINOR=${HYPR_MINOR%%.*}
if [[ -z $HYPR_VER ]]; then
  warn "could not read the Hyprland version; continuing"
elif (( HYPR_MAJOR == 0 && HYPR_MINOR < 57 )); then
  die "Hyprland $HYPR_VER detected: the patched hyprswitch 6.1.1 here targets 0.57.x"
fi
say "Hyprland ${HYPR_VER:-?}, Omarchy detected"

(( DO_BINARY )) && install_binary
[[ -x $BIN ]] || die "$BIN is missing -- run without --no-binary, or with --build"

link_plugins
install_files
apply_changes

cat <<EOF

Done. Try it:
  • tap Super+Tab and let go        -> switches to the next window
  • hold Super, tap Tab / Shift+Tab -> browse forward / back, release Super to confirm
  • three fingers up / down         -> window overview / Apps launcher
  • Caps Lock                       -> toggles Chinese/English
Notes:
  • After \`omarchy refresh hyprland\` or \`omarchy refresh shell\`, run \`./install.sh\` again.
  • \`omarchy bar ...\`, the toggles and the input panel edit the live files; \`./install.sh capture\`
    brings those edits back into the repository.
EOF
