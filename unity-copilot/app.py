"""Unity Copilot —— 本地服务。

设计上的两个取舍：
1. 用标准库 http.server 而不是 Flask/FastAPI：用户机器上没装任何 Web 框架，
   要求他 pip install 才能用会让这个工具死在第 0 步。
2. 截图预览走独立的二进制接口（<img src>），不走 JSON + base64。
   预览每 3 秒刷新一次，base64 会让流量和内存都胖 33%。
"""

from __future__ import annotations

import argparse
import codecs
import json
import os
import socket
import sys
import threading
import time
import traceback
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

from core import (ai, brief, capture, context, launcher, paths, projmap,
                  prompt, store, textio, unity, watcher)

APP_DIR = paths.APP_DIR
WEB_DIR = paths.WEB_DIR
BRIDGE_SRC = paths.BRIDGE_DIR / "UnityCopilotBridge.cs"

VERSION = "1.0.0"

STATE_LOCK = threading.Lock()
ANALYZE_LOCK = threading.Lock()
# 改写和分析各用一把锁：它们互不干扰（两个独立的 HTTP 请求），
# 但同一种操作不能并发跑两次，否则界面上会出现两份结果互相抢。
EDIT_LOCK = threading.Lock()

CFG = store.load_config()
DEDUP = store.Deduper()
HISTORY = store.load_history()

# 由 main() 赋值，/api/app/quit 要靠它把服务器关掉
SERVER = None

_runtime = {
    "analysis_running": False,
    "last_analysis_at": 0.0,
    "last_error": "",
    "last_preview": {"ts": 0.0, "jpeg": b"", "size": (0, 0)},
    "events": [],
    "event_seq": 0,
}


# ---------------------------------------------------------------- 项目状态

def current_project() -> Path | None:
    p = (CFG.get("project") or "").strip()
    if not p:
        return None
    path = Path(p)
    return path if (path / "ProjectSettings").exists() else None


# ---------------------------------------------------------------- 代码编辑

# 只允许改 Assets 下的这些类型。白名单而不是黑名单，免得哪天手滑把 .meta
# 或 scene 文件当文本写坏了。
EDIT_EXTS = {
    ".cs", ".shader", ".compute", ".hlsl", ".cginc", ".hlsl",
    ".asmdef", ".asmref", ".json", ".txt", ".md", ".uxml", ".uss",
    ".xml", ".yaml", ".inputactions",
}
MAX_EDIT_BYTES = 2 * 1024 * 1024
MAX_LIST_FILES = 3000


def _shrink(text: str, limit: int, *, keep: str = "head") -> str:
    """把一段代码裁到 limit 字符以内，保留开头或结尾。

    给模型看的"文件其余部分"只是参考上下文，不必全给；但截断处要留标记，
    否则模型会以为原文就断在这里。
    """
    if len(text) <= limit:
        return text
    if keep == "tail":
        return "// ⋯⋯ 省略上面的内容 ⋯⋯\n" + text[-limit:]
    return text[:limit] + "\n// ⋯⋯ 省略下面的内容 ⋯⋯"


def resolve_asset_path(proj: Path, rel: str) -> Path | None:
    """把用户传来的相对路径钉死在 <项目>/Assets 里，返回绝对路径。

    用 resolve() 之后比对父链，这样 ../.. 之类绕不出去。
    越界一律返回 None，调用方报错。
    """
    rel = (rel or "").strip().replace("\\", "/")
    if not rel:
        return None
    try:
        root = (proj / "Assets").resolve()
        target = (proj / rel).resolve() if not Path(rel).is_absolute() else Path(rel).resolve()
    except (OSError, RuntimeError):
        return None
    if target != root and root not in target.parents:
        return None
    return target


def list_code_files(proj: Path) -> list[dict]:
    """列出 Assets 下可编辑的文本文件，按修改时间倒序。"""
    root = proj / "Assets"
    out: list[dict] = []
    if not root.exists():
        return out
    for p in root.rglob("*"):
        if len(out) >= MAX_LIST_FILES:
            break
        try:
            if not p.is_file() or p.suffix.lower() not in EDIT_EXTS:
                continue
            rel_parts = p.relative_to(root).parts
            # 跳过 .vs/.git 这类工具缓存目录，里面的 json 不是项目代码
            if any(part.startswith(".") for part in rel_parts[:-1]):
                continue
            st = p.stat()
        except (OSError, ValueError):
            continue
        out.append({
            "path": str(p.relative_to(proj)).replace("\\", "/"),
            "name": p.name,
            "dir": str(p.parent.relative_to(root)).replace("\\", "/"),
            "size": st.st_size,
            "mtime": int(st.st_mtime),
        })
    out.sort(key=lambda x: -x["mtime"])
    return out


def decode_text(raw: bytes) -> tuple[str, str]:
    """返回 (文本, 编码)。实现移到 core/textio，读和写共用一套探测。"""
    return textio.decode_text(raw)


def read_code_file(proj: Path, rel: str) -> dict:
    p = resolve_asset_path(proj, rel)
    if p is None:
        raise ValueError("只能编辑项目 Assets 目录里的文件")
    if p.suffix.lower() not in EDIT_EXTS:
        raise ValueError(f"不支持编辑 {p.suffix} 类型的文件")
    if not p.exists():
        # 新文件：返回空内容，前端可以直接写
        return {"path": rel, "text": "", "mtime": 0, "exists": False,
                "encoding": "utf-8"}
    if p.stat().st_size > MAX_EDIT_BYTES:
        raise ValueError("文件太大（>2MB），不适合在这里编辑")
    text, encoding = decode_text(p.read_bytes())
    return {
        "path": str(p.relative_to(proj)).replace("\\", "/"),
        "text": text,
        "mtime": int(p.stat().st_mtime),
        "exists": True,
        "encoding": encoding,
    }


def save_code_file(proj: Path, rel: str, text: str,
                   base_mtime: int = 0, encoding: str = "utf-8") -> dict:
    """写回文件。base_mtime 用来发现"这期间文件被别处改过"，
    避免拿旧内容覆盖掉 Unity 或别人的修改。"""
    p = resolve_asset_path(proj, rel)
    if p is None:
        raise ValueError("只能编辑项目 Assets 目录里的文件")
    if p.suffix.lower() not in EDIT_EXTS:
        raise ValueError(f"不支持编辑 {p.suffix} 类型的文件")

    enc = encoding if encoding in ("utf-8", "utf-8-sig", "gb18030", "big5") else "utf-8"
    try:
        data = text.encode(enc)
    except UnicodeEncodeError:
        # 原文件是 GBK，但新写入了 GBK 表达不了的字符（生僻字/emoji）。
        # 这种情况只能升到 UTF-8，否则保存直接失败。
        enc = "utf-8"
        data = text.encode("utf-8")

    if len(data) > MAX_EDIT_BYTES:
        raise ValueError("内容超过 2MB，拒绝写入")

    existed = p.exists()
    if existed and base_mtime:
        cur = int(p.stat().st_mtime)
        # 2 秒容差：文件系统时间精度 + Unity 自己 touch 的误差
        if abs(cur - base_mtime) > 2:
            return {
                "ok": False, "conflict": True,
                "error": "文件在你编辑期间被改过了，保存会覆盖别人的修改",
                "mtime": cur,
            }

    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_bytes(data)
    new_mtime = int(p.stat().st_mtime)
    return {"ok": True, "created": not existed, "mtime": new_mtime,
            "bytes": len(data), "encoding": enc,
            "path": str(p.relative_to(proj)).replace("\\", "/")}



_scan_cache = {"ts": 0.0, "scripts": []}
_proj_cache = {"ts": 0.0, "path": "", "data": None}


def project_info(proj: Path, ttl: float = 30.0) -> dict:
    """项目元信息。里面要扫盘找编辑器，不能每 3 秒做一次。"""
    now = time.time()
    if _proj_cache["path"] == str(proj) and now - _proj_cache["ts"] < ttl:
        return _proj_cache["data"]
    try:
        data = unity.inspect_project(str(proj))
    except Exception as e:
        data = {"path": str(proj), "name": proj.name, "error": str(e)}
    _proj_cache.update(ts=now, path=str(proj), data=data)
    return data


def recent_scripts(proj: Path, ttl: float = 5.0) -> list[str]:
    """最近改动的脚本。state 每 3 秒轮询一次，不能每次都全量 walk Assets。"""
    now = time.time()
    if now - _scan_cache["ts"] > ttl:
        try:
            _scan_cache["scripts"] = [s.path for s in context.scan_scripts(proj)[:6]]
        except Exception:
            _scan_cache["scripts"] = []
        _scan_cache["ts"] = now
    return _scan_cache["scripts"]


_err_cache = {"ts": 0.0, "path": "", "data": []}


def cached_compile_errors(proj: Path, ttl: float = 4.0, max_items: int = 4) -> list[dict]:
    """编译错误要读 Editor.log 尾部 400KB，同样不该每次轮询都做。"""
    now = time.time()
    if _err_cache["path"] == str(proj) and now - _err_cache["ts"] < ttl:
        return _err_cache["data"]
    try:
        data = unity.compile_errors(proj, max_items=max_items)
    except Exception:
        data = []
    _err_cache.update(ts=now, path=str(proj), data=data)
    return data


def runtime_state() -> dict:
    proj = current_project()
    out = {
        "version": VERSION,
        "config": {**CFG, "ai": ai_config().to_public()},
        "project": None,
        "unity": {"open": False, "window": None},
        "bridge": None,
        "analysis": {
            "running": _runtime["analysis_running"],
            "last_at": _runtime["last_analysis_at"],
            "last_error": _runtime["last_error"],
        },
        "history_count": len(HISTORY),
    }
    # 不要把 key 明文发出去
    out["config"]["ai"].pop("api_key", None)

    if proj:
        out["project"] = project_info(proj)

        win = unity.find_open_unity(proj)
        out["unity"] = {"open": bool(win), "window": win,
                        "in_use": unity.project_in_use(proj).get("in_use")}
        if not win:
            # 进程在、窗口还没出来 = 正在加载（启动或 domain reload），
            # 这时候说"Unity 没开"会让用户以为工具坏了
            splash = capture.find_unity_splash()
            if splash:
                out["unity"]["loading"] = True
                out["unity"]["loading_title"] = splash.title
        b = unity.read_bridge_state(proj)
        if b:
            ctx = context.ProjectContext(project=proj, bridge=b)
            out["bridge"] = ctx.summary()
            out["bridge"]["stale_s"] = round(time.time() - b.get("_mtime", 0), 1)
            out["bridge"]["recent_scripts"] = recent_scripts(proj)
        errs = cached_compile_errors(proj)
        out["compile_issues"] = errs
        out["brief"] = _brief_state(proj)
    return out


_brief_cache: dict = {"at": 0.0, "data": {}}


def _brief_state(proj: Path) -> dict:
    """界面上要能看见"AI 手里到底有什么"：读了多少脚本、记住几条设计约定。"""
    now = time.time()
    if now - _brief_cache["at"] < 20 and _brief_cache["data"]:
        return _brief_cache["data"]
    try:
        b = brief.load(proj)
        files = projmap.scan(proj)
        data = {
            "rules": len(b.rules),
            "has_intro": bool(b.intro.strip()),   # 别叫 intro：会和档案正文的字符串撞名
            "path": b.path,
            "scripts": len([f for f in files if not f.tool]),
            "bytes": sum(f.size for f in files if not f.tool),
        }
    except Exception:
        data = {"rules": 0, "has_intro": False, "path": "",
                "scripts": 0, "bytes": 0}
    _brief_cache.update({"at": now, "data": data})
    return data


def ai_config() -> ai.AIConfig:
    a = CFG.get("ai", {})
    return ai.AIConfig(
        base_url=a.get("base_url") or ai.DEFAULT_BASE,
        api_key=a.get("api_key") or "",
        model=a.get("model") or ai.DEFAULT_MODEL,
        vision_model=a.get("vision_model") or "",
        vision_enabled=bool(a.get("vision_enabled", True)),
        thinking=a.get("thinking") or "auto",
        temperature=float(a.get("temperature", 0.4)),
        max_tokens=int(a.get("max_tokens", 1200)),
        stream=bool(a.get("stream", True)),
    )


# 自动触发的检查必须快：用户保存完文件要马上看到反馈，不能等十几秒思考。
# 用户主动提问、或出现编译错误时才值得多花时间深挖。
_SLOW_REASONS = {"manual", "question", "compile_error", "diagnose"}


def thinking_for(reason: str, question: str = "") -> str:
    """要不要开思维链。

    改过一次，记下原因：以前用户提问、出现编译错误时开 high，指望它多想几步。
    但自从把整个项目源码都塞进上下文（这个 RPG 16 个脚本 37KB），
    high 档会反复把 1600 行代码来回扫，实测一次推理 21565 字，
    连 16000 的额度都能吃光、正文一个字都出不来；low 档也一样，只是没那么夸张。

    材料给全了，判断该由数据支撑，而不是靠它自己脑补推演。
    所以默认关掉：同样的问题 34 秒变 3.5 秒，报出来的还是同一个真 bug。
    想强制开的人在设置里把 thinking 显式写成 low/high 即可。
    """
    forced = str(CFG.get("ai", {}).get("thinking") or "auto").lower()
    if forced in ("low", "high", "max"):
        return forced
    return "off"


# ---------------------------------------------------------------- 截图

def take_shot(*, force_mode: str | None = None, max_edge: int | None = None,
              quality: int | None = None) -> tuple[bytes, dict]:
    proj = current_project()
    cap = CFG.get("capture", {})
    mode = force_mode or cap.get("mode", "window")
    me = max_edge or int(cap.get("max_edge", 1280))
    q = quality or int(cap.get("quality", 78))

    meta = {"mode": mode, "window": None}
    if mode == "fullscreen":
        img = capture.grab_fullscreen()
    else:
        # 编辑器在 domain reload / 重启时窗口会短暂消失（hwnd 会变），
        # 直接报错会让用户以为工具坏了，所以重试一次再退回全屏。
        win = None
        for attempt in range(2):
            win = capture.find_unity_window(proj.name if proj else None)
            if win:
                break
            if attempt == 0:
                time.sleep(0.4)
        if win:
            if win.minimized:
                # 最小化时 PrintWindow 基本只能拿到空图，先还原再截
                capture.restore_window(win.hwnd)
                time.sleep(0.5)
                win = capture.find_unity_window(proj.name if proj else None) or win
            img = capture.grab_window(win.hwnd)
            meta["window"] = win.title
            if win.minimized:
                meta["restored"] = True
        else:
            img = capture.grab_fullscreen()
            meta["fallback"] = "没找到 Unity 编辑器窗口，已退回整屏截图"

    data, mime, ww, hh = capture.encode(img, max_edge=me, quality=q)
    meta.update({"width": ww, "height": hh, "bytes": len(data), "mime": mime})
    return data, meta


def ensure_window_visible(project_name: str = "", timeout_s: float = 240.0) -> None:
    """等 Unity 窗口出现后把它还原并提到前台。

    Unity 启动（尤其从没有交互控制台的进程里拉起）经常把主窗口放在最小化状态，
    坐标是屏幕外的 -25600。用户只会看到"应用说 Unity 开着，但屏幕上没有窗口"。
    所以在后台等一会儿，窗口一出现就还原。
    """
    def _run() -> None:
        end = time.time() + timeout_s
        while time.time() < end:
            win = (capture.find_unity_window(project_name or None)
                   or capture.find_unity_window())
            if win:
                if win.minimized:
                    capture.restore_window(win.hwnd)
                    _emit_event({"kind": "unity_window_restored", "title": win.title})
                return
            time.sleep(2.0)

    threading.Thread(target=_run, daemon=True).start()


# ---------------------------------------------------------------- 分析

def _emit_event(ev: dict) -> None:
    with STATE_LOCK:
        _runtime["event_seq"] += 1
        ev = {**ev, "seq": _runtime["event_seq"], "ts": time.time()}
        _runtime["events"].append(ev)
        _runtime["events"] = _runtime["events"][-60:]


def _on_watcher_event(ev: dict) -> None:
    _emit_event({"kind": "trigger", **ev})
    if not CFG.get("triggers", {}).get("auto", True):
        return
    if _runtime["analysis_running"]:
        return
    # 后台跑一次分析，结果进 SSE 队列由前端拉取
    t = threading.Thread(target=_auto_analyze, args=(ev,), daemon=True)
    t.start()


def _auto_analyze(ev: dict) -> None:
    try:
        run_analysis(question="", reason=ev.get("reason", "auto"),
                     label=ev.get("label", ""), push_only=True)
    except Exception as e:
        _emit_event({"kind": "error", "message": str(e)})


def _deep_question(reason: str, question: str) -> bool:
    """用户在真问问题，就让他拿整个项目；自动巡检则省一点。

    自动巡检每 30 秒可能跑一次，塞 40KB 源码会把额度花在没人看的地方；
    手动提问是"这个项目到底怎么回事"，这时候全给才划算 —— 也正是这类
    问题以前回答得最离谱（只看两个文件就敢下结论）。
    """
    return bool((question or "").strip()) or reason in ("manual", "diagnose")


def _context_for(proj: Path, question: str, reason: str) -> tuple[str, str, str]:
    """返回 (状态+源码材料, 项目档案, 末尾重申)。"""
    deep = _deep_question(reason, question)
    ctx = context.build(proj)
    text = ctx.to_prompt(include_code=True, focus=question,
                         budget_chars=90000 if deep else 30000)
    return text, brief.prompt_block(proj), brief.reminder(proj)


def run_analysis(*, question: str = "", reason: str = "manual",
                 label: str = "", with_shot: bool | None = None,
                 push_only: bool = False) -> dict:
    """跑一次模型分析。返回 {cards, meta, text}。"""
    global HISTORY
    if not ANALYZE_LOCK.acquire(blocking=False):
        return {"ok": False, "error": "上一次分析还没结束"}

    proj = current_project()
    if not proj:
        ANALYZE_LOCK.release()
        return {"ok": False, "error": "还没选择项目"}

    cfg = ai_config()
    if not cfg.api_key:
        ANALYZE_LOCK.release()
        return {"ok": False, "error": "还没填 API Key",
                "hint": "右上角设置 → 填入 DeepSeek 或其它 OpenAI 兼容服务的 Key"}

    _runtime["analysis_running"] = True
    started = time.time()
    try:
        ctx_text, brief_text, remind = _context_for(proj, question, reason)

        use_shot = with_shot
        if use_shot is None:
            use_shot = bool(cfg.effective_vision_model())
        images: list[bytes] = []
        shot_meta: dict = {}
        shot_error = ""
        if use_shot:
            try:
                data, shot_meta = take_shot()
                images = [data]
                _runtime["last_preview"] = {"ts": time.time(), "jpeg": data,
                                            "size": (shot_meta["width"], shot_meta["height"])}
            except Exception as e:
                shot_error = str(e)

        if shot_error:
            ctx_text += f"\n\n（截图失败：{shot_error}）"

        msgs = prompt.ambient_prompt(ctx_text, mode=reason, question=question,
                                    file=label, with_shot=bool(images),
                                    brief=brief_text, reminder=remind)
        level = thinking_for(reason, question)
        stats: dict = {}
        text = ai.complete(cfg, msgs, images=images or None, level=level, stats=stats)
        cards = prompt.parse_suggestions(text)

        # 无实质建议时不要产生噪音
        if not cards and not question.strip():
            _runtime["last_analysis_at"] = time.time()
            return {"ok": True, "cards": [], "text": text, "quiet": True,
                    "meta": _meta(started, cfg, images, shot_meta, stats, level)}

        cards, dropped = DEDUP.filter(cards) if not question.strip() else (cards, 0)
        for c in cards:
            c["ts"] = time.time()
            c["reason"] = reason
            c["id"] = f"{int(time.time()*1000)}-{c.get('key','x')}"

        item = {
            "ok": True,
            "cards": cards,
            "text": text,
            "dropped": dropped,
            "meta": _meta(started, cfg, images, shot_meta, stats, level),
        }
        if cards or question.strip():
            HISTORY = store.append_history([{
                "ts": time.time(), "cards": cards, "reason": reason,
                "label": label, "project": proj.name,
                # 存下当时的提问，历史才能还原成一段对话，而不是一堆孤儿卡片
                "question": question.strip(),
                "text": (text or "")[:3000],
                "meta": item["meta"],
            }])
            _emit_event({"kind": "suggestions", "count": len(cards),
                         "reason": reason, "label": label, "cards": cards})
        _runtime["last_analysis_at"] = time.time()
        _runtime["last_error"] = ""
        return item
    except ai.AIError as e:
        _runtime["last_error"] = str(e)
        _emit_event({"kind": "error", "message": str(e), "err_kind": e.kind})
        return {"ok": False, "error": str(e), "kind": e.kind}
    except Exception as e:
        _runtime["last_error"] = str(e)
        traceback.print_exc()
        return {"ok": False, "error": f"{type(e).__name__}: {e}"}
    finally:
        _runtime["analysis_running"] = False
        ANALYZE_LOCK.release()


def _meta(started: float, cfg: ai.AIConfig, images: list, shot: dict,
          stats: dict | None = None, level: str | None = None) -> dict:
    stats = stats or {}
    return {
        "elapsed_s": round(time.time() - started, 2),
        "model": cfg.model,
        "vision_model": cfg.effective_vision_model() if images else "",
        "with_shot": bool(images),
        "shot": shot,
        "thinking": (level or cfg.thinking),
        "tokens": stats.get("tokens") or {},
        "cost_cny": stats.get("cost_cny"),
        "peak": ai.is_peak_now(),
    }


# ---------------------------------------------------------------- HTTP

class Handler(BaseHTTPRequestHandler):
    server_version = f"UnityCopilot/{VERSION}"
    protocol_version = "HTTP/1.0"     # 便于分块流式输出

    def log_message(self, fmt, *args):  # 静音
        pass

    # ---- 工具

    def _json(self, obj, code: int = 200) -> None:
        body = json.dumps(obj, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def _err(self, msg: str, code: int = 400, **extra) -> None:
        self._json({"ok": False, "error": msg, **extra}, code)

    def _body(self) -> dict:
        try:
            n = int(self.headers.get("Content-Length") or 0)
            if n <= 0:
                return {}
            return json.loads(self.rfile.read(n).decode("utf-8", "replace") or "{}")
        except Exception:
            return {}

    def _file(self, path: Path) -> None:
        if not path.exists() or not path.is_file():
            self._err("not found", 404)
            return
        ctype = {
            ".html": "text/html; charset=utf-8",
            ".css": "text/css; charset=utf-8",
            ".js": "application/javascript; charset=utf-8",
            ".png": "image/png", ".jpg": "image/jpeg", ".svg": "image/svg+xml",
            ".json": "application/json", ".woff2": "font/woff2",
        }.get(path.suffix.lower(), "application/octet-stream")
        data = path.read_bytes()
        self.send_response(200)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-cache")
        self.end_headers()
        self.wfile.write(data)

    # ---- GET

    def do_GET(self):
        u = urlparse(self.path)
        p = u.path
        qs = parse_qs(u.query)

        if p in ("/", "/index.html"):
            return self._file(WEB_DIR / "index.html")
        if p == "/style.css":
            return self._file(WEB_DIR / "style.css")
        if p == "/app.js":
            return self._file(WEB_DIR / "app.js")

        if p == "/api/ping":
            # 第二个实例靠这个确认端口上蹲的确实是本程序，而不是别的服务
            return self._json({"app": "unity-copilot", "version": VERSION})

        if p == "/api/state":
            return self._json(runtime_state())

        if p == "/api/preview":
            try:
                data, meta = take_shot()
                self.send_response(200)
                self.send_header("Content-Type", "image/jpeg")
                self.send_header("Content-Length", str(len(data)))
                self.send_header("Cache-Control", "no-store")
                self.send_header("X-Shot-Meta", json.dumps(meta,
                                 ensure_ascii=False)[:500])
                self.end_headers()
                self.wfile.write(data)
            except Exception as e:
                self._err(str(e), 503)
            return

        if p == "/api/events":
            since = int((qs.get("since") or ["0"])[0])
            with STATE_LOCK:
                evs = [e for e in _runtime["events"] if e["seq"] > since]
            return self._json({"ok": True, "events": evs,
                               "running": _runtime["analysis_running"]})

        if p == "/api/history":
            return self._json({"ok": True, "items": HISTORY[-80:]})

        if p == "/api/brief":
            proj = current_project()
            if not proj:
                return self._json({"ok": False, "error": "还没选择项目"})
            try:
                b = brief.ensure(proj)
                st = _brief_state(proj)
                payload = {"ok": True, "intro": b.intro, "rules": b.rules,
                           "path": b.path, "count": len(b.rules)}
                # st 里的 rules 是条数，别把列表覆盖成数字
                payload.update({k: v for k, v in st.items() if k != "rules"})
                return self._json(payload)
            except Exception as e:
                return self._json({"ok": False, "error": str(e)})

        if p == "/api/models":
            try:
                names = ai.list_models(ai_config())
                return self._json({"ok": True, "models": names})
            except ai.AIError as e:
                return self._json({"ok": False, "error": str(e), "kind": e.kind})

        if p == "/api/shot-info":
            try:
                _, meta = take_shot()
                return self._json({"ok": True, **meta})
            except Exception as e:
                return self._json({"ok": False, "error": str(e)})

        if p == "/api/files":
            proj = current_project()
            if not proj:
                return self._json({"ok": False, "error": "还没有选项目"})
            return self._json({"ok": True, "files": list_code_files(proj)})

        if p == "/api/file":
            proj = current_project()
            if not proj:
                return self._json({"ok": False, "error": "还没有选项目"})
            rel = (qs.get("path") or [""])[0]
            try:
                data = read_code_file(proj, rel)
            except ValueError as e:
                return self._json({"ok": False, "error": str(e)}, 400)
            except OSError as e:
                return self._json({"ok": False, "error": f"读不了这个文件：{e}"}, 500)
            return self._json({"ok": True, **data})

        self._err("not found", 404)

    # ---- POST

    def do_POST(self):
        global CFG
        p = urlparse(self.path).path
        body = self._body()

        if p == "/api/app/quit":
            # 打包后没有控制台，关窗口不等于关进程；给界面一个明确的退出入口
            self._json({"ok": True})
            threading.Thread(target=_shutdown_server, daemon=True).start()
            return

        if p == "/api/brief":
            # 保存项目认知：说明 + 设计约定列表
            proj = current_project()
            if not proj:
                return self._json({"ok": False, "error": "还没选择项目"})
            try:
                intro = str(body.get("intro") or "")
                rules = body.get("rules")
                if not isinstance(rules, list):
                    rules = brief.load(proj).rules
                b = brief.save(proj, intro, rules)
                _brief_cache["at"] = 0.0
                return self._json({"ok": True, "intro": b.intro, "rules": b.rules,
                                   "count": len(b.rules)})
            except Exception as e:
                return self._json({"ok": False, "error": str(e)})

        if p == "/api/brief/rule":
            # 卡片上点「这是设计」走这里：把一条"刻意为之"写进档案，
            # 之后每次分析都会先读到它，同一条不会再冒出来。
            proj = current_project()
            if not proj:
                return self._json({"ok": False, "error": "还没选择项目"})
            text = str(body.get("text") or "").strip()
            title = str(body.get("title") or "").strip()
            if not text and title:
                text = f"「{title}」描述的现象属于刻意设计，不是 bug。"
            if not text:
                return self._json({"ok": False, "error": "写一句这个行为为什么是故意的"})
            try:
                b = brief.add_rule(proj, text)
                _brief_cache["at"] = 0.0
                return self._json({"ok": True, "rules": b.rules,
                                   "count": len(b.rules)})
            except Exception as e:
                return self._json({"ok": False, "error": str(e)})

        if p == "/api/brief/rule/delete":
            proj = current_project()
            if not proj:
                return self._json({"ok": False, "error": "还没选择项目"})
            try:
                b = brief.delete_rule(proj, int(body.get("index", -1)))
                _brief_cache["at"] = 0.0
                return self._json({"ok": True, "rules": b.rules})
            except Exception as e:
                return self._json({"ok": False, "error": str(e)})

        if p == "/api/config":
            try:
                upd = body.get("config") or {}
                # key 为空字符串表示"不修改"，避免前端回传空覆盖
                a = upd.get("ai") or {}
                if "api_key" in a and not a["api_key"]:
                    a.pop("api_key")
                CFG = store._deep_merge(CFG, upd)
                store.save_config(CFG)
                return self._json({"ok": True, "config": runtime_state()["config"]})
            except Exception as e:
                return self._err(str(e))

        if p == "/api/project/choose":
            path = (body.get("path") or "").strip().strip('"')
            if not path:
                return self._err("路径为空")
            proj = Path(path)
            if not (proj / "ProjectSettings").exists():
                return self._err("这个目录不是 Unity 项目（缺 ProjectSettings）")
            CFG["project"] = str(proj.resolve())
            CFG["editor_exe"] = unity.pick_editor(
                unity.read_project_version(proj), unity.discover_editors()) or ""
            store.save_config(CFG)
            return self._json({"ok": True, "project": unity.inspect_project(str(proj))})

        if p == "/api/unity/focus":
            # 编辑器被最小化后窗口坐标是屏幕外的 -25600，用户以为"Unity 没开"。
            # 这个接口把窗口还原并提到前台。
            proj = current_project()
            try:
                win = (capture.find_unity_window(proj.name if proj else None)
                       or capture.find_unity_window())
            except Exception as e:
                return self._json({"ok": False, "error": str(e)})
            if not win:
                splash = capture.find_unity_splash()
                if splash:
                    return self._json({
                        "ok": False,
                        "error": f"Unity 正在加载（{splash.title}），等它出来再看",
                        "loading": True,
                    })
                return self._json({
                    "ok": False,
                    "error": "没找到 Unity 编辑器窗口。可能还在加载，或者它被关掉了。",
                })
            was_min = win.minimized
            capture.restore_window(win.hwnd)
            return self._json({"ok": True, "restored": was_min,
                               "title": win.title, "hwnd": win.hwnd,
                               "was_minimized": was_min})

        if p == "/api/file/save":
            proj = current_project()
            if not proj:
                return self._json({"ok": False, "error": "还没有选项目"})
            rel = (body.get("path") or "").strip()
            text = body.get("text")
            if not isinstance(text, str):
                return self._json({"ok": False, "error": "没有收到内容"})
            try:
                res = save_code_file(proj, rel, text,
                                     int(body.get("base_mtime") or 0),
                                     str(body.get("encoding") or "utf-8"))
            except ValueError as e:
                return self._json({"ok": False, "error": str(e)}, 400)
            except OSError as e:
                return self._json({"ok": False, "error": f"写不进去：{e}"}, 500)

            if res.get("ok"):
                # Unity 在后台不主动扫 Assets，把窗口激活一下让它刷新并重编译
                try:
                    win = (capture.find_unity_window(proj.name)
                           or capture.find_unity_window())
                    if win:
                        capture.restore_window(win.hwnd)
                except Exception:
                    pass
            return self._json(res)

        if p == "/api/scene/open":
            # 跑过测试之后，Unity 常常停在一个空的"无标题"场景上（测试框架
            # 把 LastSceneManagerSetup 改成了临时的 InitTestScene）。
            # 这里通过 Assets/Editor/CopilotSceneOpener.cs 的文件信号把场景重新打开。
            proj = current_project()
            if not proj:
                return self._json({"ok": False, "error": "还没有选项目"})
            want = (body.get("path") or "").strip()

            if want:
                target = Path(want)
                if not target.is_absolute():
                    target = proj / want
            else:
                # 没指定就挑最像"主场景"的那个：Assets 下体积最大的 .unity
                # （场景越大通常内容越多，也比按时间排更不容易选到测试场景）
                cands = [p for p in (proj / "Assets").rglob("*.unity")
                         if "InitTestScene" not in p.name]
                if not cands:
                    return self._json({"ok": False, "error": "项目里没有 .unity 场景文件"})
                target = max(cands, key=lambda p: p.stat().st_size)

            if not target.exists():
                return self._json({"ok": False, "error": f"场景不存在：{target}"})

            opener = proj / "Assets" / "Editor" / "CopilotSceneOpener.cs"
            if not opener.exists():
                return self._json({
                    "ok": False,
                    "error": "项目里没有场景恢复脚本（Assets/Editor/CopilotSceneOpener.cs）",
                })

            flag_dir = proj / ".unity-copilot"
            flag_dir.mkdir(parents=True, exist_ok=True)
            (flag_dir / "open-scene.txt").write_text(str(target), encoding="utf-8")

            # Unity 在后台时不会主动扫 Assets，激活一下窗口让它 refresh + 执行
            try:
                win = (capture.find_unity_window(proj.name)
                       or capture.find_unity_window())
                if win:
                    capture.restore_window(win.hwnd)
            except Exception:
                pass

            return self._json({"ok": True, "opening": str(target),
                               "name": target.stem})

        if p == "/api/project/open":
            proj = current_project()
            if not proj:
                return self._err("还没选择项目")
            inuse = unity.project_in_use(proj)
            if inuse.get("in_use"):
                # 进程在跑不等于窗口可见：最小化时用户会以为没打开，顺手还原
                win = (capture.find_unity_window(proj.name)
                       or capture.find_unity_window())
                if win and win.minimized:
                    capture.restore_window(win.hwnd)
                return self._json({"ok": True, "already": True, "detail": inuse,
                                   "restored": bool(win and win.minimized)})
            exe = (body.get("editor") or CFG.get("editor_exe") or "").strip()
            if not exe or not Path(exe).exists():
                exe = unity.pick_editor(unity.read_project_version(proj),
                                       unity.discover_editors()) or ""
            if not exe:
                return self._err("没找到可用的 Unity 编辑器，请在设置里手动指定 Unity.exe")
            try:
                info = unity.launch_editor(exe, proj)
            except Exception as e:
                return self._err(f"启动失败：{e}")
            _emit_event({"kind": "unity_launch", "pid": info["pid"], "exe": exe})
            ensure_window_visible(proj.name)
            return self._json({"ok": True, "launched": info})

        if p == "/api/open-folder":
            target = (body.get("path") or str(current_project() or "")).strip()
            if not target:
                return self._err("没有可打开的路径")
            try:
                os.startfile(target)  # noqa: S606
            except Exception as e:
                return self._err(str(e))
            return self._json({"ok": True})

        if p == "/api/analyze":
            question = (body.get("question") or "").strip()
            reason = (body.get("reason") or "manual").strip()
            label = (body.get("label") or "").strip()
            with_shot = body.get("with_shot")
            res = run_analysis(question=question, reason=reason, label=label,
                               with_shot=with_shot if isinstance(with_shot, bool) else None)
            return self._json(res)

        if p == "/api/analyze/stream":
            return self._stream_analyze(body)

        if p == "/api/ai/edit":
            return self._stream_edit(body)

        if p == "/api/reveal":
            proj = current_project()
            rel = (body.get("path") or "").strip()
            line = int(body.get("line") or 1)
            if not rel:
                return self._err("路径为空")
            target = Path(rel)
            if not target.is_absolute() and proj:
                target = proj / rel
            if not target.exists():
                return self._err(f"文件不存在：{target}")
            import shutil as _sh
            import subprocess as _sp
            code = _sh.which("code")
            if code:
                try:
                    _sp.Popen([code, "-g", f"{target}:{line}"],
                              creationflags=getattr(_sp, "DETACHED_PROCESS", 0))
                    return self._json({"ok": True, "opened": "vscode"})
                except Exception:
                    pass
            try:
                os.startfile(str(target))  # noqa: S606
            except Exception as e:
                return self._err(str(e))
            return self._json({"ok": True, "opened": "default"})

        if p == "/api/install-bridge":
            proj = current_project()
            if not proj:
                return self._err("还没选择项目")
            if not BRIDGE_SRC.exists():
                return self._err("桥接脚本源文件缺失")
            dst = proj / "Assets" / "Editor" / "UnityCopilotBridge.cs"
            dst.parent.mkdir(parents=True, exist_ok=True)
            dst.write_text(BRIDGE_SRC.read_text(encoding="utf-8"), encoding="utf-8")
            _emit_event({"kind": "bridge_installed", "path": str(dst)})
            return self._json({"ok": True, "path": str(dst),
                               "note": "回到 Unity 等它编译完，状态灯会变绿"})

        self._err("not found", 404)

    # ---- SSE 流式分析

    def _stream_analyze(self, body: dict):
        question = (body.get("question") or "").strip()
        reason = (body.get("reason") or "manual").strip()
        label = (body.get("label") or "").strip()
        with_shot = body.get("with_shot")

        cfg = ai_config()
        if not cfg.api_key:
            return self._err("还没填 API Key", 400)

        proj = current_project()
        if not proj:
            return self._err("还没选择项目", 400)

        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream; charset=utf-8")
        self.send_header("Cache-Control", "no-cache")
        self.send_header("X-Accel-Buffering", "no")
        self.end_headers()

        def send(event: str, data: dict) -> None:
            try:
                self.wfile.write(
                    f"event: {event}\ndata: {json.dumps(data, ensure_ascii=False)}\n\n"
                    .encode("utf-8"))
                self.wfile.flush()
            except Exception:
                pass

        if not ANALYZE_LOCK.acquire(blocking=False):
            send("error", {"message": "上一次分析还没结束"})
            return

        _runtime["analysis_running"] = True
        try:
            level = thinking_for(reason, question)
            send("start", {"model": cfg.model,
                           "vision": cfg.effective_vision_model(),
                           "reason": reason, "thinking": level})
            ctx_text, brief_text, remind = _context_for(proj, question, reason)

            use_shot = with_shot if isinstance(with_shot, bool) else bool(
                cfg.effective_vision_model())
            images: list[bytes] = []
            shot_meta: dict = {}
            if use_shot:
                try:
                    data, shot_meta = take_shot()
                    images = [data]
                    send("shot", {"ok": True, **shot_meta})
                except Exception as e:
                    send("shot", {"ok": False, "error": str(e)})
                    ctx_text += f"\n\n（截图失败：{str(e)}）"

            msgs = prompt.ambient_prompt(ctx_text, mode=reason,
                                        question=question, file=label,
                                        with_shot=bool(images),
                                        brief=brief_text, reminder=remind)
            buf: list[str] = []
            stats: dict = {}

            def on_delta(piece: str) -> None:
                buf.append(piece)
                send("delta", {"text": piece})

            # 思考阶段可能长达十几秒、正文一个字都不输出，界面会像卡死。
            # 把思维链的进度（只发字数，不发内容）节流推给前端当进度条。
            think = {"chars": 0, "sent": 0}

            def on_reasoning(piece: str) -> None:
                think["chars"] += len(piece)
                if think["chars"] - think["sent"] >= 120 or think["chars"] < 40:
                    think["sent"] = think["chars"]
                    send("think", {"chars": think["chars"]})

            t0 = time.time()
            text = ai.complete(cfg, msgs, on_delta=on_delta, images=images or None,
                               level=level, stats=stats, on_reasoning=on_reasoning)
            cards = prompt.parse_suggestions(text)
            dropped = 0
            if not question.strip():
                cards, dropped = DEDUP.filter(cards)
            for c in cards:
                c["ts"] = time.time()
                c["reason"] = reason
                c["id"] = f"{int(time.time()*1000)}-{c.get('key','x')}"

            if cards or question.strip():
                globals()["HISTORY"] = store.append_history([{
                    "ts": time.time(), "cards": cards, "reason": reason,
                    "label": label, "project": proj.name,
                    "question": question.strip(),
                    # 提问可能只得到一段白话而不是卡片，原文留着才能还原对话
                    "text": (text or "")[:3000],
                    "meta": _meta(t0, cfg, images, shot_meta, stats, level),
                }])

            send("done", {
                "ok": True, "cards": cards, "dropped": dropped,
                "quiet": (not cards and not question.strip()),
                "meta": _meta(t0, cfg, images, shot_meta, stats, level),
            })
            _runtime["last_analysis_at"] = time.time()
        except ai.AIError as e:
            send("error", {"message": str(e), "kind": e.kind})
        except Exception as e:
            traceback.print_exc()
            send("error", {"message": f"{type(e).__name__}: {e}"})
        finally:
            _runtime["analysis_running"] = False
            ANALYZE_LOCK.release()


    # ---- SSE 流式代码改写

    def _stream_edit(self, body: dict):
        """让模型改一段代码，流式把结果推回来。

        真正的写盘动作由前端做（用户要在 diff 上确认），这里只产出代码。
        这样即使模型改坏了，用户也没损失——没点「应用」之前文件一个字节都没动。
        """
        instruction = (body.get("instruction") or "").strip()
        rel = (body.get("path") or "").strip()
        text = body.get("text") or ""
        whole = bool(body.get("whole"))
        try:
            start = int(body.get("start") or 0)
            end = int(body.get("end") or 0)
        except (TypeError, ValueError):
            start = end = 0

        if not instruction:
            return self._err("先说一句要改什么", 400)
        if not rel:
            return self._err("还没打开文件", 400)

        proj = current_project()
        if not proj:
            return self._err("还没选择项目", 400)
        if resolve_asset_path(proj, rel) is None:
            return self._err("只能改项目 Assets 里的文件", 400)

        cfg = ai_config()
        if not cfg.api_key:
            return self._err("还没填 API Key", 400)

        # 前端传来的偏移量可能已经过期（用户在这期间又敲了几个字），先夹回范围内，
        # 否则切片会静默切错位置。
        n = len(text)
        start = max(0, min(start, n))
        end = max(start, min(end, n))
        if whole or end - start < 1:
            whole = True
            code, rest = text, ""
            if len(code) > 24000:
                return self._err(
                    "整个文件太长（超过 24000 字符），先选中要改的那一段再试", 400)
            if not code.strip():
                return self._err("文件是空的，没有可以改的内容", 400)
        else:
            code = text[start:end]
            before, after = text[:start], text[end:]
            rest = (_shrink(before, 5000, keep="tail")
                    + "\n// ⋯⋯ 以上是这段之前的代码 ⋯⋯\n"
                    + _shrink(after, 5000, keep="head"))

        # 只改几行的时候没必要开大思考，延迟差好几秒；整文件重写才值得多想。
        level = "high" if (whole or len(code) > 2500) else "low"
        need = 800 + int(len(code) / 2.0)      # 中文字符→token 的粗略换算，留足余量
        mt = max(cfg.max_tokens_for(level),
                 need + ai.REASONING_ALLOWANCE.get(level, 4096))

        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream; charset=utf-8")
        self.send_header("Cache-Control", "no-cache")
        self.send_header("X-Accel-Buffering", "no")
        self.end_headers()

        def send(event: str, data: dict) -> None:
            try:
                self.wfile.write(
                    f"event: {event}\ndata: {json.dumps(data, ensure_ascii=False)}\n\n"
                    .encode("utf-8"))
                self.wfile.flush()
            except Exception:
                pass

        if not EDIT_LOCK.acquire(blocking=False):
            send("error", {"message": "上一次改写还没结束，等它跑完"})
            return

        try:
            send("start", {"model": cfg.model, "level": level,
                           "whole": whole, "lines": code.count("\n") + 1})
            msgs = prompt.edit_prompt(rel, instruction, code,
                                      whole=whole, rest=rest,
                                      brief=brief.prompt_block(proj)
                                      if proj else "")
            buf: list[str] = []
            stats: dict = {}

            def on_delta(piece: str) -> None:
                buf.append(piece)
                send("delta", {"text": piece})

            think = {"chars": 0, "sent": 0}

            def on_reasoning(piece: str) -> None:
                think["chars"] += len(piece)
                if think["chars"] - think["sent"] >= 120 or think["chars"] < 40:
                    think["sent"] = think["chars"]
                    send("think", {"chars": think["chars"]})

            t0 = time.time()
            raw = ai.complete(cfg, msgs, on_delta=on_delta, level=level,
                              stats=stats, on_reasoning=on_reasoning,
                              max_tokens=mt)
            lang, out = prompt.parse_code_block(raw)

            # 流被截断时围栏没有闭合，parse 会拿不到代码块。这时退一步：
            # 去掉首行的 ```csharp，剩下的当代码，但明确告诉用户可能不完整。
            truncated = False
            if not out.strip() and raw.lstrip().startswith("```"):
                first_nl = raw.find("\n")
                out = raw[first_nl + 1:] if first_nl > 0 else ""
                lang, truncated = "csharp", True

            if lang == "text":
                return send("done", {"ok": False, "message": out.strip()[:500],
                                     "meta": _meta(t0, cfg, [], {}, stats, level)})
            if not out.strip():
                return send("done", {"ok": False,
                                     "message": "模型没返回代码，换个说法再试一次",
                                     "meta": _meta(t0, cfg, [], {}, stats, level)})

            send("done", {
                "ok": True,
                "code": out,
                "whole": whole,
                "start": start,
                "end": end,
                "truncated": truncated,
                "meta": _meta(t0, cfg, [], {}, stats, level),
            })
        except ai.AIError as e:
            send("error", {"message": str(e), "kind": e.kind})
        except Exception as e:
            traceback.print_exc()
            send("error", {"message": f"{type(e).__name__}: {e}"})
        finally:
            EDIT_LOCK.release()


# ---------------------------------------------------------------- 启动

def free_port(start: int = 8770, tries: int = 40) -> int:
    """找一个真正空闲的端口。

    注意：Windows 上 SO_REUSEADDR 允许两个进程绑同一端口（和 Linux 语义不同），
    所以「bind 成功」不等于「没人用」——必须先用 connect 探一下有没有人在监听。
    """
    for i in range(tries):
        port = start + i
        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as probe:
            probe.settimeout(0.25)
            if probe.connect_ex(("127.0.0.1", port)) == 0:
                continue  # 已有服务在监听
        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
            try:
                s.bind(("127.0.0.1", port))
            except OSError:
                continue
        return port
    raise RuntimeError("找不到可用端口")


def _shutdown_server(delay: float = 0.35) -> None:
    """让 serve_forever 返回。界面上那个「退出」按钮走这里。"""
    time.sleep(delay)
    global SERVER
    try:
        if SERVER is not None:
            SERVER.shutdown()
    except Exception:
        pass


def _bring_up_unity(proj: Path) -> None:
    """把编辑器弄到屏幕上，必要时启动它。

    整段跑在后台线程里：Unity 首次加载要几十秒，不能连带把界面窗口也拖住，
    否则用户点了图标半分钟没动静，会以为程序坏了。
    """
    try:
        st = unity.project_in_use(proj)
        # 只靠进程命令行判断不够稳：开机首次调 PowerShell 偶尔超时返回空列表，
        # 于是又拉起一个 Unity 抢同一个项目锁，把用户正在用的那个编辑器挤掉
        # （实测每次都触发一轮 90 秒的重新加载）。窗口枚举很快，作为第二信号。
        open_win = None
        if not st.get("in_use"):
            try:
                open_win = (capture.find_unity_window(proj.name)
                            or capture.find_unity_window())
            except Exception:
                open_win = None
        # 还有第三种情况：Unity 正在加载（窗口标题还没带上项目名），
        # 这时上面两个信号都可能暂时为假。宁可少启动一次——重复启动会抢走
        # 项目锁、把用户正在用的编辑器挤掉，代价比「少开一次」大得多。
        busy = st.get("in_use") or open_win or unity.unity_processes()
        if st.get("in_use"):
            print(f"Unity 已经在跑这个项目（pid={st.get('pid')}），直接复用", flush=True)
            # 进程在跑不等于屏幕上有窗口：最小化时坐标是屏幕外的 -25600
            ensure_window_visible(proj.name, timeout_s=20)
        elif busy:
            title = open_win.title if open_win else "已有 Unity.exe 在运行"
            print(f"检测到编辑器已在运行（{title}），不重复启动", flush=True)
            ensure_window_visible(proj.name, timeout_s=20)
        else:
            exe = CFG.get("editor_exe") or unity.pick_editor(
                unity.read_project_version(proj), unity.discover_editors())
            if exe:
                info = unity.launch_editor(exe, proj)
                print(f"正在启动 Unity：{Path(exe).parent.parent.name}  pid={info['pid']}",
                      flush=True)
                ensure_window_visible(proj.name)
            else:
                print("没找到 Unity 编辑器，请手动启动或去设置里指定路径", flush=True)
    except Exception as e:
        print(f"准备 Unity 失败：{e}", flush=True)


def main() -> None:
    global SERVER
    ap = argparse.ArgumentParser(description="Unity Copilot")
    ap.add_argument("--port", type=int, default=8770)
    ap.add_argument("--no-open", action="store_true", help="只起服务，不开窗口")
    ap.add_argument("--no-launch", action="store_true", help="只起界面，不自动打开 Unity")
    ap.add_argument("--browser", action="store_true", help="用默认浏览器，不开独立窗口")
    ap.add_argument("--app", action="store_true", help="源码运行时也开独立窗口")
    args = ap.parse_args()

    launcher.setup_logging()
    launcher.cleanup_stale_exe()
    print(f"\n=== {time.strftime('%Y-%m-%d %H:%M:%S')} "
          f"{'exe' if paths.is_frozen() else '源码'}启动 ===", flush=True)

    # 用户会连点两下图标。第二个进程只负责把窗口叫到前面然后退出；
    # 否则它会再抢一次 Unity 的项目锁，把正在用的编辑器挤掉。
    mutex = launcher.acquire_single_instance()
    if mutex is None:
        prev = launcher.read_port()
        if launcher.is_our_service(prev):
            print(f"已有实例在跑（{prev}），打开窗口后退出", flush=True)
            if not args.no_open:
                launcher.open_app_window(f"http://127.0.0.1:{prev}/")
            return
        # 端口文件是上次异常退出留下的，自己起一份

    store.DATA_DIR.mkdir(parents=True, exist_ok=True)

    port = free_port(args.port)
    srv = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    srv.daemon_threads = True
    SERVER = srv
    launcher.write_port(port)

    w = watcher.Watcher(
        get_state=lambda: {
            "project": current_project(),
            "triggers": CFG.get("triggers", {}),
            "enabled": True,
        },
        emit=_on_watcher_event,
    )
    w.start()

    url = f"http://127.0.0.1:{port}/"
    print(f"已启动：{url}", flush=True)

    # 窗口先出来，Unity 在后头慢慢起
    proj = current_project()
    if not args.no_open:
        want_app = (paths.is_frozen() or args.app) and not args.browser
        if want_app:
            threading.Timer(0.35, lambda: launcher.open_app_window(url)).start()
        else:
            threading.Timer(0.5, lambda: webbrowser.open(url)).start()

    # 打开 Unity + 项目（用户要求「打开应用就同时打开编辑器和项目」）
    if proj and CFG.get("auto_launch_unity", True) and not args.no_launch:
        threading.Thread(target=_bring_up_unity, args=(proj,), daemon=True).start()

    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        print("收到 Ctrl+C，退出", flush=True)
    finally:
        w.stop()
        try:
            srv.server_close()
        except Exception:
            pass
        launcher.release_single_instance(mutex)
        # 残留的守护线程（截图 / SSE）可能把进程吊住不退，直接收摊
        print("已退出", flush=True)
        os._exit(0)


if __name__ == "__main__":
    main()
