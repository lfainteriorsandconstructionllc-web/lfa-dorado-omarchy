#!/bin/bash
set -euo pipefail

THEME_SLUG="${1:-}"
[[ $THEME_SLUG == "lfa-dorado" ]] || exit 0

# Apply LFA Dorado Freedesktop icon theme to GTK and Qt apps (including Folio)
gsettings set org.gnome.desktop.interface icon-theme 'LFA' || true

CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/qtengine/config.json"
if [[ -f $CONFIG ]] && command -v jq >/dev/null 2>&1; then
  real_cfg=$(realpath "$CONFIG")
  if jq --arg icon_theme "LFA" '.theme.iconTheme = $icon_theme' "$real_cfg" >"$real_cfg.lfa-tmp"; then
    mv "$real_cfg.lfa-tmp" "$real_cfg"
  else
    rm -f "$real_cfg.lfa-tmp"
  fi
fi
