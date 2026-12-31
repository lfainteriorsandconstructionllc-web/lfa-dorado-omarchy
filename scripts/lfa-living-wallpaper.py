#!/usr/bin/env python3
"""LFA Living Landscapes for Omarchy (Hyprland) — Dynamic Weather & Time Wallpaper Engine."""

import argparse
import datetime
import json
import pathlib
import subprocess
import sys
import time
import urllib.parse
import urllib.request

DATA_DIR = pathlib.Path.home() / ".local/share/lfa-living-landscapes"
PHOTOS_DIR = DATA_DIR / "photos"
SCENES_FILE = DATA_DIR / "scenes.json"
CONFIG_FILE = pathlib.Path.home() / ".config/lfa-living-landscapes.json"
STATE_DIR = pathlib.Path.home() / ".local/state/lfa-living-landscapes"
WEATHER_CACHE = STATE_DIR / "weather.json"
STATE_FILE = STATE_DIR / "state.json"

DEFAULT_CONFIG = {
    "latitude": 40.7128,
    "longitude": -74.0060,
    "timezone": "auto",
    "calendar_mode": "day_of_month",
    "scene": "auto",
    "season_override": "auto",
    "condition_override": "auto",
}


def load_config():
    cfg = dict(DEFAULT_CONFIG)
    if CONFIG_FILE.exists():
        try:
            cfg.update(json.loads(CONFIG_FILE.read_text()))
        except Exception:
            pass
    else:
        wp = pathlib.Path.home() / ".local/state/omarchy/settings/weather.json"
        if wp.exists():
            try:
                d = json.loads(wp.read_text())
                if isinstance(d.get("latitude"), (int, float)) and isinstance(d.get("longitude"), (int, float)):
                    cfg["latitude"] = float(d["latitude"])
                    cfg["longitude"] = float(d["longitude"])
            except Exception:
                pass
    return cfg


def save_config(cfg):
    CONFIG_FILE.parent.mkdir(parents=True, exist_ok=True)
    CONFIG_FILE.write_text(json.dumps(cfg, ensure_ascii=False, indent=2) + "\n")


def classify_wmo(code):
    if code in (71, 73, 75, 77, 85, 86):
        return "snow"
    if code in (56, 57, 66, 67):
        return "freezing-rain"
    if code in (95, 96, 99):
        return "storm"
    if code in (51, 53, 55, 61, 63, 65, 80, 81, 82):
        return "rain"
    if code in (45, 48):
        return "fog"
    if code == 3:
        return "overcast"
    if code in (1, 2):
        return "cloudy"
    return "clear" if code == 0 else "unknown"


def get_season(now_dt, latitude, override="auto"):
    if override and override != "auto":
        return override
    month = now_dt.month - 1
    if latitude < 0:
        month = (month + 6) % 12
    if 2 <= month <= 4:
        return "spring"
    if 5 <= month <= 7:
        return "summer"
    if 8 <= month <= 10:
        return "autumn"
    return "winter"


def fetch_weather(cfg):
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    lat = float(cfg["latitude"])
    lon = float(cfg["longitude"])
    tz = cfg.get("timezone", "auto")
    url = (
        "https://api.open-meteo.com/v1/forecast"
        f"?latitude={lat:.4f}&longitude={lon:.4f}"
        "&current=temperature_2m,is_day,precipitation,rain,snowfall,weather_code,cloud_cover,snow_depth"
        "&daily=sunrise,sunset"
        f"&timezone={urllib.parse.quote(tz)}"
        "&forecast_days=2&past_days=1&timeformat=unixtime"
    )
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "LFA-Living-Landscapes-Omarchy/1.0"})
        with urllib.request.urlopen(req, timeout=10) as resp:
            raw = resp.read(256 * 1024).decode("utf-8")
            data = json.loads(raw)
            if "current" in data and "daily" in data:
                WEATHER_CACHE.write_text(raw)
                return data, True
    except Exception:
        pass
    if WEATHER_CACHE.exists():
        try:
            return json.loads(WEATHER_CACHE.read_text()), False
        except Exception:
            pass
    return None, False


def compute_solar_and_weather(cfg, weather):
    now_epoch = time.time()
    now_local = datetime.datetime.now().astimezone()
    season = get_season(now_local, float(cfg["latitude"]), cfg.get("season_override", "auto"))

    condition = "unknown"
    ground_snow = False
    is_night = now_local.hour < 7 or now_local.hour >= 19
    is_sunset = 17 <= now_local.hour <= 18
    temp = None
    live = False

    if weather and isinstance(weather.get("current"), dict):
        cur = weather["current"]
        age = abs(now_epoch - float(cur.get("time", 0)))
        if age < 10800:
            live = True
            condition = classify_wmo(int(cur.get("weather_code", -1)))
            temp = cur.get("temperature_2m")
            snow_depth = float(cur.get("snow_depth") or 0)
            ground_snow = snow_depth >= 0.005 or condition == "snow"

        daily = weather.get("daily") or {}
        times = daily.get("time") or []
        rises = daily.get("sunrise") or []
        sets = daily.get("sunset") or []
        idx = 0
        for j, t in enumerate(times):
            if now_epoch >= t:
                idx = j
        if idx < len(rises) and idx < len(sets) and sets[idx] > rises[idx]:
            rise, sunset_t = float(rises[idx]), float(sets[idx])
            is_night = now_epoch < rise or now_epoch > sunset_t
            is_sunset = (sunset_t - 2400) <= now_epoch <= (sunset_t + 900)

    override = cfg.get("condition_override", "auto")
    if override and override != "auto":
        if override == "night":
            is_night, is_sunset, condition = True, False, "clear"
        elif override == "sunset":
            is_night, is_sunset, condition = False, True, "clear"
        else:
            is_night, is_sunset, condition = False, False, override
            ground_snow = override == "snow"

    return {
        "season": season,
        "condition": condition,
        "ground_snow": ground_snow,
        "is_night": is_night,
        "is_sunset": is_sunset,
        "temperature": temp,
        "live": live,
        "local_time": now_local.isoformat(timespec="minutes"),
    }


def pick_scene_key(scenes, cfg, explicit_scene=None):
    keys = list(scenes.keys())
    if explicit_scene and explicit_scene in scenes:
        return explicit_scene
    if cfg.get("scene") and cfg["scene"] != "auto" and cfg["scene"] in scenes:
        return cfg["scene"]
    day = datetime.datetime.now().day
    return keys[(day - 1) % len(keys)]


def resolve_photo(scene_obj, st):
    season = st["season"]
    seasons_map = scene_obj.get("seasons") or {}
    base = seasons_map.get(season) if isinstance(seasons_map.get(season), dict) else scene_obj
    if st["ground_snow"]:
        snow_map = scene_obj.get("snow") or {}
        if snow_map:
            base = snow_map

    cloudy_conditions = {"rain", "freezing-rain", "storm", "fog", "overcast", "cloudy"}
    candidates = []
    if st["is_night"]:
        if st["condition"] in cloudy_conditions and scene_obj.get("nightCloudy"):
            candidates.append(scene_obj["nightCloudy"])
        if st["ground_snow"] and scene_obj.get("snowNight"):
            candidates.append(scene_obj["snowNight"])
        candidates.extend([base.get("night"), scene_obj.get("night")])
    elif st["is_sunset"] and (base.get("sunset") or scene_obj.get("sunset")):
        candidates.extend([base.get("sunset"), scene_obj.get("sunset"), base.get("day"), scene_obj.get("day")])
    elif st["condition"] in cloudy_conditions:
        candidates.extend([base.get("cloudy"), scene_obj.get("cloudy"), base.get("day"), scene_obj.get("day")])
    else:
        if st["ground_snow"] and scene_obj.get("snowDay"):
            candidates.append(scene_obj["snowDay"])
        candidates.extend([base.get("day"), scene_obj.get("day")])

    for name in candidates:
        if not name:
            continue
        p = PHOTOS_DIR / f"{name}.webp"
        if p.exists():
            return p
    return DATA_DIR / "LFA-Noche-Azul.jpg"


def current_omarchy_theme():
    p = pathlib.Path.home() / ".local/state/omarchy/current/theme.name"
    if p.exists():
        return p.read_text().strip().lower()
    return ""


def main():
    parser = argparse.ArgumentParser(description="LFA Living Landscapes dynamic wallpaper for Omarchy")
    parser.add_argument("--scene", help="Force a specific scene key (or 'auto')")
    parser.add_argument("--set-scene", help="Save a fixed scene (or 'auto') to config and apply it")
    parser.add_argument("--next", action="store_true", help="Advance to the next scene and save it")
    parser.add_argument("--location", nargs=3, metavar=("LAT", "LON", "TZ"), help="Save latitude, longitude, and IANA timezone")
    parser.add_argument("--list", action="store_true", help="List all 31 scenes")
    parser.add_argument("--status", action="store_true", help="Show current state without changing wallpaper")
    parser.add_argument("--only-when-lfa-theme", action="store_true", help="Skip if active Omarchy theme is not lfa-dorado")
    parser.add_argument("--force", action="store_true", help="Re-apply wallpaper even if unchanged")
    args = parser.parse_args()

    scenes = json.loads(SCENES_FILE.read_text())
    cfg = load_config()

    if args.list:
        for i, (k, v) in enumerate(scenes.items(), 1):
            print(f"{i:2d}. {k:15s} — {v.get('label', k)}")
        return 0

    if args.location:
        cfg["latitude"] = float(args.location[0])
        cfg["longitude"] = float(args.location[1])
        cfg["timezone"] = args.location[2]
        save_config(cfg)

    if args.set_scene:
        if args.set_scene != "auto" and args.set_scene not in scenes:
            print(f"Escena desconocida: {args.set_scene}. Usa --list para ver las 31 escenas.", file=sys.stderr)
            return 2
        cfg["scene"] = args.set_scene
        save_config(cfg)

    if args.next:
        keys = list(scenes.keys())
        cur = pick_scene_key(scenes, cfg)
        nxt = keys[(keys.index(cur) + 1) % len(keys)]
        cfg["scene"] = nxt
        save_config(cfg)

    if args.only_when_lfa_theme:
        theme = current_omarchy_theme()
        if theme and theme != "lfa-dorado":
            return 0

    weather, fetched_live = fetch_weather(cfg)
    st = compute_solar_and_weather(cfg, weather)
    scene_key = pick_scene_key(scenes, cfg, explicit_scene=args.scene)
    photo = resolve_photo(scenes[scene_key], st)

    prev = {}
    if STATE_FILE.exists():
        try:
            prev = json.loads(STATE_FILE.read_text())
        except Exception:
            pass

    info = {
        "scene": scene_key,
        "label": scenes[scene_key].get("label", scene_key),
        "photo": str(photo),
        "season": st["season"],
        "condition": st["condition"],
        "is_night": st["is_night"],
        "is_sunset": st["is_sunset"],
        "temperature_c": st["temperature"],
        "weather_live": st["live"],
        "fetched_now": fetched_live,
        "updated_at": st["local_time"],
    }

    if args.status:
        print(json.dumps(info, ensure_ascii=False, indent=2))
        return 0

    if args.force or prev.get("photo") != str(photo):
        res = subprocess.run(["omarchy", "theme", "bg", "set", str(photo)], capture_output=True, text=True)
        if res.returncode != 0:
            print(res.stderr.strip() or f"omarchy theme bg set failed ({res.returncode})", file=sys.stderr)
            return res.returncode

    STATE_DIR.mkdir(parents=True, exist_ok=True)
    STATE_FILE.write_text(json.dumps(info, ensure_ascii=False, indent=2) + "\n")
    print(f"LFA Living Landscapes: {info['label']} ({photo.name}) | {st['season']} · {st['condition']} · {'noche' if st['is_night'] else 'día'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
