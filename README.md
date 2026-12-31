# LFA Dorado for Omarchy

One-command installation pack that brings the **LFA Dorado / LFA AI OS** visual identity, icon theme, desktop widgets, and **LFA Living Landscapes** dynamic weather wallpapers natively to **[Omarchy Linux](https://omarchy.org/)** (Arch Linux + Hyprland + Quickshell).

Created by **LFA Interiors and Construction LLC**.

---

## What's Included

1. **Full `LFA Dorado` Omarchy Theme (`theme/theme.toml`)**
   - Slate charcoal (`#1e242a` / `#22282f`) and soft gold (`#d1b57b`) palette with 12.3:1 foreground contrast.
   - Glassy translucent top bar, floating bottom glass dock with golden border and official **LFA AI OS** launcher button (`lfa-boton.png`), rounded windows with soft shadows, and matching launcher/menu/lock/notification styling.
2. **LFA Golden Icon Pack (`icons/LFA`) + Automatic Theme Hook**
   - Golden folders, disks, trash, and colored status icons for GTK and Qt apps (including Folio), applied automatically via an Omarchy `theme-set` hook whenever `lfa-dorado` is active.
3. **Original LFA Desktop & Bar Widgets (Native Quickshell Plugins)**
   - **Right-side Desktop Column (`lfa.desktop-widgets`)** on the desktop bottom layer:
     - **Clima**: Live Open-Meteo current weather + 4-day forecast (automatically follows your Omarchy weather location).
     - **Sistema**: Port of `org.lfa.sistema` — animated CPU (gold), Memory (copper), Disk (olive), and Temperature bars.
     - **Últimas noticias**: Port of `org.lfa.noticias` — live Spanish RSS headlines with click-to-open links.
   - **Bar Widgets**: `lfa.menu` (official golden LFA button), `lfa.sistema`, and `lfa.noticias`.
4. **LFA Living Landscapes Dynamic Weather Wallpapers**
   - Installs all **31 scenes (161 WebP photos)** from [`lfa-living-landscapes-kde`](https://github.com/lfainteriorsandconstructionllc-web/lfa-living-landscapes-kde) and a lightweight `systemd --user` timer (every 15 min) that updates the wallpaper by season, solar time, and live Open-Meteo weather while `lfa-dorado` is active.
5. **Multi-Agent Build Tuning (Non-Destructive)**
   - Adds balanced parallel job caps for Cargo (`~/.cargo/config.toml`) and Gradle (`~/.gradle/gradle.properties`) only if those files do not already exist.

---

## One-Line Install (Omarchy)

```bash
curl -fsSL https://raw.githubusercontent.com/lfainteriorsandconstructionllc-web/lfa-dorado-omarchy/main/install.sh | bash
```

Or clone and run locally:

```bash
git clone https://github.com/lfainteriorsandconstructionllc-web/lfa-dorado-omarchy.git
cd lfa-dorado-omarchy
./install.sh
```

Optional flags:
- `--no-widgets` — skip desktop & bar widgets (`lfa.sistema`, `lfa.noticias`, `lfa.desktop-widgets`)
- `--no-landscapes` — skip downloading the 31 dynamic weather scenes & timer
- `--no-tuning` — skip Cargo/Gradle build limits

Your existing `~/.config/omarchy/shell.json` and `~/.config/qtengine/config.json` are backed up automatically to `~/.local/state/omarchy/lfa-dorado-backups/`.

---

## Set Your City / Customize

```bash
# Set your city for both the bar weather panel and desktop Clima widget
omarchy-weather-location --set "Your City" LAT,LON --country US

# Set your coordinates & timezone for LFA Living Landscapes
lfa-living-wallpaper --location LAT LON America/New_York --force

# Explore the 31 scenes
lfa-living-wallpaper --list
lfa-living-wallpaper --next
lfa-living-wallpaper --set-scene lake
```

To customize the RSS feed for **Últimas noticias**, add `"news_rss": "https://..."` to `~/.config/lfa-living-landscapes.json`.

---

## Uninstall

```bash
curl -fsSL https://raw.githubusercontent.com/lfainteriorsandconstructionllc-web/lfa-dorado-omarchy/main/uninstall.sh | bash
```

## License

**GPL-3.0-or-later** — see [LICENSE](LICENSE) and [CREDITS.md](CREDITS.md).
