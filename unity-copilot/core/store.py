"""配置与历史持久化。"""

from __future__ import annotations

import hashlib
import json
import os
import time
from pathlib import Path

from . import paths

APP_DIR = paths.APP_DIR
DATA_DIR = paths.DATA_DIR
CONFIG_PATH = paths.CONFIG_PATH

DEFAULTS = {
    "project": "",
    "editor_exe": "",
    "auto_launch_unity": True,
    "onboarded": False,
    "ai": {
        "base_url": "https://api.deepseek.com",
        "api_key": "",
        "model": "deepseek-chat",
        "vision_model": "",
        "vision_enabled": True,
        "temperature": 0.4,
        "max_tokens": 1200,
        "stream": True,
    },
    "capture": {
        "mode": "window",       # window | fullscreen
        "interval_s": 30,       # 自动巡检间隔，0 = 关闭
        "max_edge": 1280,
        "quality": 78,
    },
    "triggers": {
        "auto": True,
        "on_script_save": True,
        "on_play_start": True,
        "on_compile_error": True,
    },
}


def _deep_merge(base: dict, over: dict) -> dict:
    out = dict(base)
    for k, v in (over or {}).items():
        if isinstance(v, dict) and isinstance(out.get(k), dict):
            out[k] = _deep_merge(out[k], v)
        else:
            out[k] = v
    return out


def load_config() -> dict:
    cfg = DEFAULTS
    if CONFIG_PATH.exists():
        try:
            raw = json.loads(CONFIG_PATH.read_text(encoding="utf-8"))
            cfg = _deep_merge(DEFAULTS, raw)
        except Exception:
            pass
    # 环境变量作为兜底（方便在 CI / 脚本里注入）
    env_key = os.environ.get("UNITY_COPILOT_API_KEY") or os.environ.get("DEEPSEEK_API_KEY")
    if env_key and not cfg["ai"].get("api_key"):
        cfg["ai"]["api_key"] = env_key
    return cfg


def save_config(cfg: dict) -> None:
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    tmp = CONFIG_PATH.with_suffix(".json.tmp")
    tmp.write_text(json.dumps(cfg, ensure_ascii=False, indent=2), encoding="utf-8")
    tmp.replace(CONFIG_PATH)


# ---------------------------------------------------------------- 历史

HISTORY_PATH = DATA_DIR / "history.json"
MAX_HISTORY = 300


def load_history() -> list[dict]:
    if not HISTORY_PATH.exists():
        return []
    try:
        data = json.loads(HISTORY_PATH.read_text(encoding="utf-8"))
        return data if isinstance(data, list) else []
    except Exception:
        return []


def append_history(items: list[dict]) -> list[dict]:
    hist = load_history()
    hist.extend(items)
    hist = hist[-MAX_HISTORY:]
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    try:
        HISTORY_PATH.write_text(json.dumps(hist, ensure_ascii=False, indent=1),
                                encoding="utf-8")
    except Exception:
        pass
    return hist


# ---------------------------------------------------------------- 去重

class Deduper:
    """同一问题反复出现只提示一次。

    模型每 30 秒看到同一个编译错误，就会每 30 秒说一次同一句话。
    按「标题 + 正文首行 + 涉及文件行号」做指纹，2 小时内静默重复项。
    """

    def __init__(self, window_s: float = 7200):
        self.window = window_s
        self.seen: dict[str, float] = {}

    def _key(self, card: dict) -> str:
        raw = (card.get("title", "") + "|" +
               (card.get("body", "").splitlines() or [""])[0][:120] + "|" +
               ",".join(f"{r['file']}:{r['line']}" for r in card.get("refs", [])))
        return hashlib.md5(raw.encode("utf-8")).hexdigest()[:16]

    def filter(self, cards: list[dict]) -> tuple[list[dict], int]:
        now = time.time()
        kept, dropped = [], 0
        for c in cards:
            k = self._key(c)
            last = self.seen.get(k)
            if last is not None and now - last < self.window:
                dropped += 1
                continue
            self.seen[k] = now
            c["key"] = k
            kept.append(c)
        # 定期清理过期指纹
        if len(self.seen) > 500:
            self.seen = {k: v for k, v in self.seen.items()
                         if now - v < self.window}
        return kept, dropped
