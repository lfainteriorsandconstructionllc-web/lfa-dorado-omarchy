#!/usr/bin/env bash
# LFA Dorado Suite — One-Click Installer for Omarchy Linux (Hyprland + Quickshell)
# License: GPL-3.0-or-later
set -euo pipefail

REPO_URL="${LFA_REPO_URL:-https://github.com/lfainteriorsandconstructionllc-web/lfa-dorado-omarchy.git}"
LANDSCAPES_URL="${LFA_LANDSCAPES_URL:-https://github.com/lfainteriorsandconstructionllc-web/lfa-living-landscapes-kde.git}"

INSTALL_WIDGETS=1
INSTALL_LANDSCAPES=1
INSTALL_TUNING=1

for arg in "$@"; do
  case "$arg" in
    --no-widgets) INSTALL_WIDGETS=0 ;;
    --no-landscapes) INSTALL_LANDSCAPES=0 ;;
    --no-tuning) INSTALL_TUNING=0 ;;
    -h|--help)
      cat <<'USAGE'
LFA Dorado Suite Installer for Omarchy

Usage:
  ./install.sh [--no-widgets] [--no-landscapes] [--no-tuning]

One-line remote install:
  curl -fsSL https://raw.githubusercontent.com/lfainteriorsandconstructionllc-web/lfa-dorado-omarchy/main/install.sh | bash
USAGE
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 2
      ;;
  esac
done

command -v omarchy >/dev/null 2>&1 || {
  echo "Error: 'omarchy' CLI not found. This pack is designed for Omarchy Linux." >&2
  exit 1
}

TMP_WORK=""
cleanup() { [[ -n "$TMP_WORK" && -d "$TMP_WORK" ]] && rm -rf "$TMP_WORK"; }
trap cleanup EXIT

# Support both local checkout and `curl | bash`
SCRIPT_DIR=""
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

if [[ -n "$SCRIPT_DIR" && -f "$SCRIPT_DIR/theme/theme.toml" ]]; then
  SRC="$SCRIPT_DIR"
else
  TMP_WORK="$(mktemp -d)"
  echo "==> Downloading LFA Dorado for Omarchy..."
  git clone --depth 1 "$REPO_URL" "$TMP_WORK/pack"
  SRC="$TMP_WORK/pack"
fi

BACKUP_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/lfa-dorado-backups/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP_DIR"

for cfg in "$HOME/.config/omarchy/shell.json" "$HOME/.config/qtengine/config.json"; do
  if [[ -f "$cfg" ]]; then
    cp -- "$cfg" "$BACKUP_DIR/$(basename "$cfg")"
  fi
done
echo "==> Backed up existing configs to $BACKUP_DIR"

echo "==> 1/6 Installing LFA Dorado Omarchy theme..."
mkdir -p "$HOME/.config/omarchy/themes"
rm -rf "$HOME/.config/omarchy/themes/lfa-dorado"
cp -a "$SRC/theme" "$HOME/.config/omarchy/themes/lfa-dorado"

echo "==> 2/6 Installing LFA golden icon theme & launcher emblem..."
mkdir -p "$HOME/.local/share/icons/hicolor/512x512/apps" \
         "$HOME/.local/share/icons/hicolor/128x128/apps" \
         "$HOME/.local/share/icons/hicolor/64x64/apps"
rm -rf "$HOME/.local/share/icons/LFA"
cp -a "$SRC/icons/LFA" "$HOME/.local/share/icons/LFA"
cp "$SRC/icons/LFA/apps/512/lfa-boton.png" "$HOME/.local/share/icons/hicolor/512x512/apps/lfa-boton.png"
if command -v magick >/dev/null 2>&1; then
  magick "$SRC/icons/LFA/apps/512/lfa-boton.png" -resize 128x128 "$HOME/.local/share/icons/hicolor/128x128/apps/lfa-boton.png"
  magick "$SRC/icons/LFA/apps/512/lfa-boton.png" -resize 64x64 "$HOME/.local/share/icons/hicolor/64x64/apps/lfa-boton.png"
fi
gtk-update-icon-cache -f -t "$HOME/.local/share/icons/LFA" 2>/dev/null || true
gtk-update-icon-cache -f -t "$HOME/.local/share/icons/hicolor" 2>/dev/null || true

omarchy hook install theme-set "$SRC/hooks/lfa-dorado-icons.sh"

echo "==> 3/6 Installing Omarchy Shell plugins (LFA Menu, Sistema, Noticias, Desktop Widgets)..."
mkdir -p "$HOME/.local/share/lfa-widgets" "$HOME/.config/omarchy/plugins"
cp "$SRC/scripts/fetch-widgets.py" "$HOME/.local/share/lfa-widgets/fetch-widgets.py"
chmod +x "$HOME/.local/share/lfa-widgets/fetch-widgets.py"

for pl in lfa.menu lfa.sistema lfa.noticias lfa.desktop-widgets; do
  if [[ $INSTALL_WIDGETS -eq 0 && "$pl" != "lfa.menu" ]]; then
    continue
  fi
  rm -rf "$HOME/.config/omarchy/plugins/$pl"
  cp -a "$SRC/plugins/$pl" "$HOME/.config/omarchy/plugins/$pl"
done

if [[ $INSTALL_LANDSCAPES -eq 1 ]]; then
  echo "==> 4/6 Installing LFA Living Landscapes (31 dynamic weather scenes)..."
  mkdir -p "$HOME/.local/share/lfa-living-landscapes/photos" "$HOME/.local/bin" "$HOME/.config/systemd/user"
  cp "$SRC/scripts/lfa-living-wallpaper.py" "$HOME/.local/share/lfa-living-landscapes/lfa-living-wallpaper.py"
  chmod +x "$HOME/.local/share/lfa-living-landscapes/lfa-living-wallpaper.py"
  ln -sf "$HOME/.local/share/lfa-living-landscapes/lfa-living-wallpaper.py" "$HOME/.local/bin/lfa-living-wallpaper"

  LAND_TMP="$(mktemp -d)"
  git clone --depth 1 "$LANDSCAPES_URL" "$LAND_TMP/landscapes"
  cp -a "$LAND_TMP/landscapes/contents/images/photos/"* "$HOME/.local/share/lfa-living-landscapes/photos/"
  cp -a "$LAND_TMP/landscapes/contents/images/LFA-Noche-Azul.jpg" "$HOME/.local/share/lfa-living-landscapes/"

  python3 - "$LAND_TMP/landscapes/contents/ui/SceneCatalog.js" "$HOME/.local/share/lfa-living-landscapes/scenes.json" <<'PYEOF'
import json, pathlib, re, sys
src = pathlib.Path(sys.argv[1]).read_text()
m = re.search(r'var extras=(\{.*?\});\n', src, re.S)
assert m, "SceneCatalog extras not found"
extras = json.loads(m.group(1))
slim = {
    k: {
        "name": v.get("name", k),
        "label": v.get("label", k),
        "day": v.get("day", ""),
        "cloudy": v.get("cloudy", ""),
        "night": v.get("night", ""),
        "nightCloudy": v.get("nightCloudy", ""),
        "sunset": v.get("sunset", ""),
        "snowDay": v.get("snowDay", ""),
        "snowNight": v.get("snowNight", ""),
        "seasons": v.get("seasons", {}),
        "snow": v.get("snow", {}),
    }
    for k, v in extras.items()
}
pathlib.Path(sys.argv[2]).write_text(json.dumps(slim, ensure_ascii=False, indent=2) + "\n")
PYEOF
  rm -rf "$LAND_TMP"

  cp "$SRC/systemd/lfa-living-landscapes.service" "$HOME/.config/systemd/user/"
  cp "$SRC/systemd/lfa-living-landscapes.timer" "$HOME/.config/systemd/user/"
  systemctl --user daemon-reload
  systemctl --user enable --now lfa-living-landscapes.timer
else
  echo "==> 4/6 Skipping LFA Living Landscapes (--no-landscapes)."
fi

if [[ $INSTALL_TUNING -eq 1 ]]; then
  echo "==> 5/6 Applying non-destructive Cargo & Gradle multi-agent build limits..."
  mkdir -p "$HOME/.cargo" "$HOME/.gradle"
  [[ -f "$HOME/.cargo/config.toml" ]] || cp "$SRC/tuning/cargo-config.toml" "$HOME/.cargo/config.toml"
  [[ -f "$HOME/.gradle/gradle.properties" ]] || cp "$SRC/tuning/gradle.properties" "$HOME/.gradle/gradle.properties"
else
  echo "==> 5/6 Skipping build tuning (--no-tuning)."
fi

echo "==> 6/6 Configuring Omarchy Shell & activating LFA Dorado..."
python3 - "$INSTALL_WIDGETS" <<'PYEOF'
import json, pathlib, sys
install_widgets = sys.argv[1] == "1"
p = pathlib.Path.home() / ".config/omarchy/shell.json"
if not p.exists():
    default_p = pathlib.Path("/usr/share/omarchy/config/omarchy/shell.json")
    cfg = json.loads(default_p.read_text()) if default_p.exists() else {"version": 1, "bar": {"layout": {}}, "dock": {}, "plugins": []}
else:
    cfg = json.loads(p.read_text())

cfg.setdefault("bar", {})["background"] = "glassy"
layout = cfg["bar"].setdefault("layout", {})

left = [w for w in layout.get("left", []) if w.get("id") not in ("omarchy.menu", "lfa.menu")]
layout["left"] = [{"id": "lfa.menu"}] + left

for w in layout.get("center", []):
    if w.get("id") == "omarchy.clock":
        w["format"] = "ddd h:mm AP"
        w["formatAlt"] = "d MMMM yyyy"

if install_widgets:
    right = [w for w in layout.get("right", []) if w.get("id") not in ("lfa.noticias", "lfa.sistema", "omarchy.monitor")]
    idx = next((i for i, w in enumerate(right) if w.get("id") == "omarchy.power"), len(right))
    right[idx:idx] = [{"id": "lfa.noticias"}, {"id": "lfa.sistema"}]
    layout["right"] = right

    plugins = cfg.setdefault("plugins", [])
    if not any(isinstance(x, dict) and x.get("id") == "lfa.desktop-widgets" for x in plugins):
        plugins.append({"id": "lfa.desktop-widgets", "enabled": True})

dock = cfg.setdefault("dock", {})
dock["position"] = "bottom"
dock["visibility"] = "always"
dock["background"] = "glassy"

p.parent.mkdir(parents=True, exist_ok=True)
p.write_text(json.dumps(cfg, ensure_ascii=False, indent=2) + "\n")
PYEOF

omarchy-shell shell reloadPlugins 2>/dev/null || true
omarchy theme set lfa-dorado
if [[ $INSTALL_LANDSCAPES -eq 1 && -x "$HOME/.local/bin/lfa-living-wallpaper" ]]; then
  "$HOME/.local/bin/lfa-living-wallpaper" --force || true
fi

echo ""
echo "LFA Dorado Suite installed and activated!"
echo "Tip: Set your city for weather & dynamic landscapes with:"
echo "  omarchy-weather-location --set \"Your City\" LAT,LON --country US"
echo "  lfa-living-wallpaper --location LAT LON America/New_York --force"
