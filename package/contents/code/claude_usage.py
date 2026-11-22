#!/usr/bin/env python3
"""Backend del widget Claude Usage.

Imprime un JSON con:
  - subscription: límites del plan (ventana de 5 h, semanal...) consultados al
    endpoint que usa Claude Code para `/usage` (no documentado, puede cambiar).
  - local: tokens usados según los logs de ~/.claude/projects/**/*.jsonl.

Uso: claude_usage.py [--force] [--min-interval SEGUNDOS] [--no-remote]
"""
import json
import os
import sys
import time
import urllib.error
import urllib.request
from collections import defaultdict
from datetime import datetime, timedelta

CONFIG_DIR = os.path.expanduser(os.environ.get("CLAUDE_CONFIG_DIR", "~/.claude"))
CREDS = os.path.join(CONFIG_DIR, ".credentials.json")
PROJECTS = os.path.join(CONFIG_DIR, "projects")
CACHE_DIR = os.path.join(
    os.environ.get("XDG_CACHE_HOME", os.path.expanduser("~/.cache")), "claude-usage-widget"
)
REMOTE_CACHE = os.path.join(CACHE_DIR, "remote.json")
LOCAL_CACHE = os.path.join(CACHE_DIR, "local-files.json")
USAGE_URL = "https://api.anthropic.com/api/oauth/usage"

LIMIT_LABELS = {
    "session": "Sesión (5 h)",
    "weekly_all": "Semanal (todos los modelos)",
    "weekly_opus": "Semanal (Opus)",
    "weekly_sonnet": "Semanal (Sonnet)",
    "weekly_fable": "Semanal (Fable)",
    "weekly_oauth_apps": "Semanal (apps)",
    "weekly_cowork": "Semanal (Cowork)",
}
LEGACY_KEYS = [
    ("five_hour", "session", "session"),
    ("seven_day", "weekly_all", "weekly"),
    ("seven_day_opus", "weekly_opus", "weekly"),
    ("seven_day_sonnet", "weekly_sonnet", "weekly"),
]


def read_json(path, default=None):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return default


def write_json(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(data, f)
    os.replace(tmp, path)


# --------------------------------------------------------------------------
# Límites de la suscripción
# --------------------------------------------------------------------------

def label_for(kind):
    if kind in LIMIT_LABELS:
        return LIMIT_LABELS[kind]
    return kind.replace("_", " ").capitalize()


def parse_remote(data):
    limits = []
    if isinstance(data.get("limits"), list) and data["limits"]:
        for lim in data["limits"]:
            if lim.get("percent") is None:
                continue
            kind = lim.get("kind", "?")
            limits.append({
                "kind": kind,
                "group": lim.get("group") or "",
                "label": label_for(kind),
                "percent": float(lim["percent"]),
                "resets_at": lim.get("resets_at"),
                "severity": lim.get("severity") or "normal",
                "active": bool(lim.get("is_active")),
            })
    else:
        for key, kind, group in LEGACY_KEYS:
            v = data.get(key)
            if isinstance(v, dict) and v.get("utilization") is not None:
                limits.append({
                    "kind": kind, "group": group, "label": label_for(kind),
                    "percent": float(v["utilization"]), "resets_at": v.get("resets_at"),
                    "severity": "normal", "active": False,
                })

    breakdown = []
    bd = data.get("seven_day_breakdown")
    if isinstance(bd, dict):
        for row in bd.get("rows") or []:
            breakdown.append({
                "name": row.get("display_name") or row.get("key"),
                "percent": row.get("percent") or 0,
            })

    extra = data.get("extra_usage") or {}
    return {
        "limits": limits,
        "breakdown": breakdown,
        "extra_usage_enabled": bool(extra.get("is_enabled")),
        "extra_usage_percent": extra.get("utilization"),
    }


def fetch_remote(force, min_interval):
    cached = read_json(REMOTE_CACHE)
    now = time.time()
    if cached and not force and now - cached.get("fetched", 0) < min_interval:
        return cached["result"]

    creds = read_json(CREDS)
    oauth = (creds or {}).get("claudeAiOauth") or {}
    token = oauth.get("accessToken")
    base = {"plan": oauth.get("subscriptionType"), "available": False, "stale": False}

    def fallback(msg):
        if cached and cached.get("result", {}).get("available"):
            res = dict(cached["result"])
            res.update(stale=True, error=msg)
            return res
        return dict(base, error=msg)

    if not token:
        return fallback("No hay sesión de Claude Code (ejecuta `claude` e inicia sesión)")
    if oauth.get("expiresAt") and oauth["expiresAt"] / 1000 < now:
        return fallback("Token expirado: abre Claude Code para renovarlo")

    req = urllib.request.Request(USAGE_URL, headers={
        "Authorization": "Bearer " + token,
        "anthropic-beta": "oauth-2025-04-20",
        "Accept": "application/json",
        "User-Agent": "claude-usage-widget/1.0",
    })
    try:
        with urllib.request.urlopen(req, timeout=15) as r:
            data = json.loads(r.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        msg = {401: "Sesión no válida: abre Claude Code para renovarla",
               429: "Demasiadas consultas, se reintentará"}.get(e.code, f"HTTP {e.code}")
        return fallback(msg)
    except (urllib.error.URLError, TimeoutError, OSError, ValueError) as e:
        return fallback(f"Sin conexión ({e.__class__.__name__})")

    result = dict(base, available=True, error=None, **parse_remote(data))
    result["fetched_at"] = datetime.now().astimezone().isoformat()
    write_json(REMOTE_CACHE, {"fetched": now, "result": result})
    return result


# --------------------------------------------------------------------------
# Estadísticas locales (logs JSONL)
# --------------------------------------------------------------------------

def short_model(model):
    m = model.replace("claude-", "")
    parts = m.split("-")
    # claude-opus-5-5 -> Opus 5.5 ; claude-sonnet-4-5-20250929 -> Sonnet 4.5
    name = parts[0].capitalize()
    nums = [p for p in parts[1:] if p.isdigit() and len(p) <= 2]
    return f"{name} {'.'.join(nums)}".strip()


def project_name(cwd, dirname):
    if cwd:
        home = os.path.expanduser("~")
        return cwd.replace(home, "~", 1) if cwd.startswith(home) else cwd
    return dirname


def summarize_file(path):
    """Agrega por día (local) / modelo / proyecto los tokens de un archivo."""
    days = defaultdict(lambda: defaultdict(lambda: [0, 0, 0, 0, 0]))  # in,out,cr,cw,msgs
    seen = set()
    project = None
    dirname = os.path.basename(os.path.dirname(path))
    try:
        f = open(path, encoding="utf-8", errors="replace")
    except OSError:
        return None
    with f:
        for line in f:
            if '"usage"' not in line:
                continue
            try:
                d = json.loads(line)
            except ValueError:
                continue
            msg = d.get("message")
            if not isinstance(msg, dict) or d.get("type") != "assistant":
                continue
            u = msg.get("usage")
            model = msg.get("model") or ""
            if not isinstance(u, dict) or not model or model.startswith("<"):
                continue
            key = (msg.get("id"), d.get("requestId"))
            if key in seen:
                continue
            seen.add(key)
            if project is None and d.get("cwd"):
                project = d["cwd"]
            ts = d.get("timestamp")
            try:
                day = datetime.fromisoformat(ts.replace("Z", "+00:00")).astimezone().date().isoformat()
            except (AttributeError, ValueError):
                continue
            row = days[day][model]
            row[0] += u.get("input_tokens") or 0
            row[1] += u.get("output_tokens") or 0
            row[2] += u.get("cache_read_input_tokens") or 0
            row[3] += u.get("cache_creation_input_tokens") or 0
            row[4] += 1
    return {"project": project_name(project, dirname),
            "days": {k: dict(v) for k, v in days.items()}}


def local_stats():
    cache = read_json(LOCAL_CACHE, {}) or {}
    new_cache = {}
    summaries = []
    for root, _dirs, files in os.walk(PROJECTS):
        for name in files:
            if not name.endswith(".jsonl"):
                continue
            path = os.path.join(root, name)
            try:
                st = os.stat(path)
            except OSError:
                continue
            sig = f"{st.st_mtime_ns}:{st.st_size}"
            entry = cache.get(path)
            if entry and entry.get("sig") == sig:
                summ = entry["summary"]
            else:
                summ = summarize_file(path)
                if summ is None:
                    continue
            new_cache[path] = {"sig": sig, "summary": summ}
            summaries.append(summ)
    try:
        write_json(LOCAL_CACHE, new_cache)
    except OSError:
        pass

    today = datetime.now().astimezone().date()
    week_days = [(today - timedelta(days=i)).isoformat() for i in range(6, -1, -1)]
    week_set = set(week_days)

    def empty():
        return {"input": 0, "output": 0, "cache_read": 0, "cache_write": 0, "messages": 0}

    def add(acc, row):
        acc["input"] += row[0]
        acc["output"] += row[1]
        acc["cache_read"] += row[2]
        acc["cache_write"] += row[3]
        acc["messages"] += row[4]

    tot_today, tot_week = empty(), empty()
    daily = {d: empty() for d in week_days}
    by_model = defaultdict(empty)
    by_project = defaultdict(empty)
    for s in summaries:
        for day, models in s["days"].items():
            if day not in week_set:
                continue
            for model, row in models.items():
                add(tot_week, row)
                add(daily[day], row)
                add(by_model[short_model(model)], row)
                add(by_project[s["project"]], row)
                if day == week_days[-1]:
                    add(tot_today, row)

    def finish(acc):
        acc["total"] = acc["input"] + acc["output"] + acc["cache_read"] + acc["cache_write"]
        return acc

    def ranked(dct, n):
        rows = [dict(finish(v), name=k) for k, v in dct.items()]
        rows.sort(key=lambda r: r["total"], reverse=True)
        return rows[:n]

    return {
        "today": finish(tot_today),
        "week": finish(tot_week),
        "daily": [dict(finish(daily[d]), date=d) for d in week_days],
        "by_model": ranked(by_model, 6),
        "by_project": ranked(by_project, 6),
    }


def main():
    args = sys.argv[1:]
    force = "--force" in args
    min_interval = 240
    if "--min-interval" in args:
        try:
            min_interval = int(args[args.index("--min-interval") + 1])
        except (IndexError, ValueError):
            pass
    out = {"updated": datetime.now().astimezone().isoformat()}
    if "--no-remote" in args:
        out["subscription"] = {"available": False, "error": "Consulta remota desactivada"}
    else:
        out["subscription"] = fetch_remote(force, min_interval)
    try:
        out["local"] = local_stats()
    except Exception as e:  # nunca romper el widget por los logs
        out["local"] = None
        out["local_error"] = str(e)
    json.dump(out, sys.stdout, ensure_ascii=False)


if __name__ == "__main__":
    main()
