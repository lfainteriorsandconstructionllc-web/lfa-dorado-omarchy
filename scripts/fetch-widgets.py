#!/usr/bin/env python3
"""Bounded data fetcher for LFA Dorado Omarchy widgets (weather, stats, news)."""

import datetime
import email.utils
import json
import os
import pathlib
import shutil
import sys
import time
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET

MAX_BYTES = 512 * 1024
USER_AGENT = "LFA-Dorado-Omarchy/1.0"
DEFAULT_RSS = "https://news.google.com/rss?hl=es-419&gl=US&ceid=US:es-419"

WMO_ES = {
    0: ("Despejado", "󰖙", "󰖔"),
    1: ("Mayormente despejado", "󰖕", "󰼱"),
    2: ("Parcialmente nublado", "󰖕", "󰼱"),
    3: ("Nublado", "󰖐", "󰖐"),
    45: ("Niebla", "󰖑", "󰖑"),
    48: ("Niebla helada", "󰖑", "󰖑"),
    51: ("Llovizna ligera", "󰖗", "󰖗"),
    53: ("Llovizna", "󰖗", "󰖗"),
    55: ("Llovizna intensa", "󰖗", "󰖗"),
    56: ("Llovizna helada", "󰙿", "󰙿"),
    57: ("Llovizna helada", "󰙿", "󰙿"),
    61: ("Lluvia ligera", "󰖗", "󰖗"),
    63: ("Lluvia moderada", "󰖖", "󰖖"),
    65: ("Lluvia fuerte", "󰖖", "󰖖"),
    66: ("Lluvia helada", "󰙿", "󰙿"),
    67: ("Lluvia helada", "󰙿", "󰙿"),
    71: ("Nieve ligera", "󰖘", "󰖘"),
    73: ("Nieve moderada", "󰖘", "󰖘"),
    75: ("Nieve intensa", "󰼶", "󰼶"),
    77: ("Granizo fino", "󰖘", "󰖘"),
    80: ("Chubascos ligeros", "󰖗", "󰖗"),
    81: ("Chubascos", "󰖖", "󰖖"),
    82: ("Chubascos fuertes", "󰖖", "󰖖"),
    85: ("Nevadas ligeras", "󰖘", "󰖘"),
    86: ("Nevadas fuertes", "󰼶", "󰼶"),
    95: ("Tormenta", "󰙾", "󰙾"),
    96: ("Tormenta con granizo", "󰙾", "󰙾"),
    99: ("Tormenta severa", "󰙾", "󰙾"),
}

DAYS_ES = ["Lun", "Mar", "Mié", "Jue", "Vie", "Sáb", "Dom"]


def load_location():
    loc = {"name": "New York, NY", "latitude": 40.7128, "longitude": -74.0060, "timezone": "auto", "country": "US"}
    has_saved = False
    wp = pathlib.Path.home() / ".local/state/omarchy/settings/weather.json"
    if wp.exists():
        try:
            d = json.loads(wp.read_text())
            if isinstance(d.get("name"), str) and d["name"].strip():
                loc["name"] = d["name"].strip()[:60]
                has_saved = True
            if isinstance(d.get("latitude"), (int, float)):
                loc["latitude"] = float(d["latitude"])
            if isinstance(d.get("longitude"), (int, float)):
                loc["longitude"] = float(d["longitude"])
            if isinstance(d.get("country"), str) and d["country"].strip():
                loc["country"] = d["country"].strip()[:4]
        except Exception:
            pass
    if not has_saved:
        try:
            req = urllib.request.Request("https://geo.omarchy.org/", headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(req, timeout=5) as resp:
                g = json.loads(resp.read(16384).decode("utf-8", errors="replace"))
                if isinstance(g.get("name"), str) and g["name"].strip():
                    loc["name"] = g["name"].strip()[:60]
                if isinstance(g.get("latitude"), (int, float)):
                    loc["latitude"] = float(g["latitude"])
                if isinstance(g.get("longitude"), (int, float)):
                    loc["longitude"] = float(g["longitude"])
                if isinstance(g.get("country"), str) and g["country"].strip():
                    loc["country"] = g["country"].strip()[:4]
        except Exception:
            pass
    lp = pathlib.Path.home() / ".config/lfa-living-landscapes.json"
    if lp.exists():
        try:
            d = json.loads(lp.read_text())
            if isinstance(d.get("timezone"), str) and d["timezone"].strip():
                loc["timezone"] = d["timezone"].strip()[:60]
        except Exception:
            pass
    return loc


def cmd_stats():
    def read_cpu():
        parts = list(map(int, open("/proc/stat").readline().split()[1:8]))
        return sum(parts) - parts[3] - parts[4], sum(parts)

    a1, t1 = read_cpu()
    time.sleep(0.15)
    a2, t2 = read_cpu()
    cpu = min(100, max(0, round(100 * (a2 - a1) / max(1, t2 - t1))))

    mi = {}
    for line in open("/proc/meminfo"):
        if ":" in line:
            k, v = line.split(":", 1)
            mi[k] = int(v.split()[0])
    mt = mi.get("MemTotal", 1)
    mu = mt - mi.get("MemAvailable", mi.get("MemFree", 0))
    ram = min(100, max(0, round(100 * mu / max(1, mt))))

    du = shutil.disk_usage("/")
    disk = min(100, max(0, round(100 * du.used / max(1, du.total))))

    temps = []
    for i in range(12):
        p = f"/sys/class/thermal/thermal_zone{i}/temp"
        if os.path.exists(p):
            try:
                v = int(open(p).read().strip()) // 1000
                if 15 < v < 115:
                    temps.append(v)
            except Exception:
                pass
    temp = max(temps) if temps else 0

    print(json.dumps({
        "cpu": cpu,
        "ram": ram,
        "disk": disk,
        "temp": temp,
        "ramDetail": f"{mu / 1048576:.1f}/{mt / 1048576:.1f} GB",
        "diskDetail": f"{du.used / 1073741824:.0f}/{du.total / 1073741824:.0f} GB",
    }, ensure_ascii=False))


def cmd_weather():
    loc = load_location()
    url = (
        "https://api.open-meteo.com/v1/forecast"
        f"?latitude={loc['latitude']:.4f}&longitude={loc['longitude']:.4f}"
        "&current=temperature_2m,apparent_temperature,relative_humidity_2m,is_day,weather_code,wind_speed_10m"
        "&daily=weather_code,temperature_2m_max,temperature_2m_min"
        f"&timezone={urllib.parse.quote(loc['timezone'])}"
        "&forecast_days=5"
    )
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=10) as resp:
        raw = resp.read(MAX_BYTES).decode("utf-8", errors="replace")
    d = json.loads(raw)
    cur = d.get("current") or {}
    code = int(cur.get("weather_code", 0))
    is_day = int(cur.get("is_day", 1)) == 1
    desc, day_ic, night_ic = WMO_ES.get(code, ("Variable", "󰖕", "󰼱"))
    tc = float(cur.get("temperature_2m", 0.0))
    fc = float(cur.get("apparent_temperature", tc))
    tf = tc * 9.0 / 5.0 + 32.0
    ff = fc * 9.0 / 5.0 + 32.0
    use_f = loc.get("country", "US") == "US"

    daily = d.get("daily") or {}
    days_out = []
    dates = daily.get("time") or []
    codes = daily.get("weather_code") or []
    maxs = daily.get("temperature_2m_max") or []
    mins = daily.get("temperature_2m_min") or []
    for i in range(min(4, len(dates), len(codes), len(maxs), len(mins))):
        dt = datetime.date.fromisoformat(dates[i])
        day_lbl = "Hoy" if i == 0 else DAYS_ES[dt.weekday()]
        _, d_ic, _ = WMO_ES.get(int(codes[i]), ("", "󰖕", "󰖕"))
        hi = round(float(maxs[i]) * 9.0 / 5.0 + 32.0) if use_f else round(float(maxs[i]))
        lo = round(float(mins[i]) * 9.0 / 5.0 + 32.0) if use_f else round(float(mins[i]))
        days_out.append({"day": day_lbl, "icon": d_ic, "hi": f"{hi}°", "lo": f"{lo}°"})

    print(json.dumps({
        "ok": True,
        "city": loc["name"],
        "temp": f"{round(tf)}°F" if use_f else f"{round(tc)}°C",
        "tempAlt": f"{round(tc)}°C" if use_f else f"{round(tf)}°F",
        "feels": f"{round(ff)}°F" if use_f else f"{round(fc)}°C",
        "humidity": f"{int(cur.get('relative_humidity_2m', 0))}%",
        "wind": f"{round(float(cur.get('wind_speed_10m', 0)))} km/h",
        "condition": desc,
        "icon": day_ic if is_day else night_ic,
        "days": days_out,
        "updated": datetime.datetime.now().strftime("%I:%M %p").lstrip("0"),
    }, ensure_ascii=False))


def relative_es(pub_str):
    try:
        dt = email.utils.parsedate_to_datetime(pub_str)
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=datetime.timezone.utc)
        mins = max(0, round((datetime.datetime.now(datetime.timezone.utc) - dt).total_seconds() / 60))
        if mins < 60:
            return f"hace {mins} min"
        hrs = round(mins / 60)
        if hrs < 24:
            return f"hace {hrs} h"
        return f"hace {round(hrs / 24)} d"
    except Exception:
        return ""


def cmd_news():
    rss_url = DEFAULT_RSS
    cfg_path = pathlib.Path.home() / ".config/lfa-living-landscapes.json"
    if cfg_path.exists():
        try:
            u = str(json.loads(cfg_path.read_text()).get("news_rss", "")).strip()
            if u.startswith("https://"):
                rss_url = u
        except Exception:
            pass

    req = urllib.request.Request(rss_url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=10) as resp:
        raw = resp.read(MAX_BYTES)
    root = ET.fromstring(raw)
    items = []
    for item in root.findall("./channel/item")[:14]:
        title = (item.findtext("title") or "").strip()
        link = (item.findtext("link") or "").strip()
        pub = (item.findtext("pubDate") or "").strip()
        source = (item.findtext("source") or "").strip()
        if not title or not (link.startswith("https://") or link.startswith("http://")):
            continue
        if source and title.endswith(" - " + source):
            title = title[: -(len(source) + 3)].strip()
        ago = relative_es(pub)
        meta = " · ".join([x for x in (source[:40], ago) if x])
        items.append({
            "title": title[:180],
            "link": link[:512],
            "meta": meta[:80],
        })
    print(json.dumps({"ok": True, "items": items}, ensure_ascii=False))


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else ""
    try:
        if mode == "stats":
            cmd_stats()
        elif mode == "weather":
            cmd_weather()
        elif mode == "news":
            cmd_news()
        else:
            print(json.dumps({"ok": False, "error": "usage: stats|weather|news"}))
            return 2
    except Exception as exc:
        print(json.dumps({"ok": False, "error": str(exc)[:120]}))
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
