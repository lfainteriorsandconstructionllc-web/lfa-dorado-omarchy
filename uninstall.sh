#!/usr/bin/env bash
# LFA Dorado Suite — Clean Uninstaller for Omarchy Linux
set -euo pipefail

echo "==> Disabling LFA Living Landscapes timer..."
systemctl --user disable --now lfa-living-landscapes.timer 2>/dev/null || true
rm -f "$HOME/.config/systemd/user/lfa-living-landscapes.service" \
      "$HOME/.config/systemd/user/lfa-living-landscapes.timer"
systemctl --user daemon-reload 2>/dev/null || true

echo "==> Removing LFA shell plugins, hook, scripts, and assets..."
rm -rf "$HOME/.config/omarchy/plugins/lfa.menu" \
       "$HOME/.config/omarchy/plugins/lfa.sistema" \
       "$HOME/.config/omarchy/plugins/lfa.noticias" \
       "$HOME/.config/omarchy/plugins/lfa.desktop-widgets" \
       "$HOME/.config/omarchy/hooks/theme-set.d/lfa-dorado-icons.sh" \
       "$HOME/.config/omarchy/themes/lfa-dorado" \
       "$HOME/.local/share/lfa-widgets" \
       "$HOME/.local/share/lfa-living-landscapes" \
       "$HOME/.local/bin/lfa-living-wallpaper" \
       "$HOME/.local/share/icons/LFA" \
       "$HOME/.local/share/icons/hicolor/512x512/apps/lfa-boton.png" \
       "$HOME/.local/share/icons/hicolor/128x128/apps/lfa-boton.png" \
       "$HOME/.local/share/icons/hicolor/64x64/apps/lfa-boton.png"

if [[ -f "$HOME/.config/omarchy/shell.json" ]]; then
  python3 - <<'PYEOF'
import json, pathlib
p = pathlib.Path.home() / ".config/omarchy/shell.json"
cfg = json.loads(p.read_text())
layout = cfg.get("bar", {}).get("layout", {})
left = [w for w in layout.get("left", []) if w.get("id") != "lfa.menu"]
if not any(w.get("id") == "omarchy.menu" for w in left):
    left.insert(0, {"id": "omarchy.menu"})
layout["left"] = left
layout["right"] = [w for w in layout.get("right", []) if w.get("id") not in ("lfa.sistema", "lfa.noticias")]
cfg["plugins"] = [x for x in cfg.get("plugins", []) if not (isinstance(x, dict) and x.get("id") == "lfa.desktop-widgets")]
p.write_text(json.dumps(cfg, ensure_ascii=False, indent=2) + "\n")
PYEOF
fi

omarchy-shell shell reloadPlugins 2>/dev/null || true
omarchy theme set tokyo-night 2>/dev/null || true
echo "LFA Dorado Suite removed. Config backups (if any) remain in ~/.local/state/omarchy/lfa-dorado-backups/."
