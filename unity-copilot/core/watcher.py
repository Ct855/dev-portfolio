"""事件监听：把"用户在做什么"变成触发信号。

比定时截屏更省也更准：
- 用户改完一个脚本保存 → 立刻看一次（此刻最需要建议）
- 从 Play 切回编辑模式 → 看一次（刚跑完，有真实运行时表现）
- 出现新的编译错误 → 看一次（这是硬信号，必须提示）

轮询实现而不是文件系统事件：Assets 目录动辄上万文件，
FileSystemWatcher 在这类项目上会漏事件且难以在虚拟化目录上工作。
1.5 秒扫一次 mtime 的开销远小于一次模型调用。
"""

from __future__ import annotations

import threading
import time
from collections import deque
from pathlib import Path

from . import context, unity


class Watcher(threading.Thread):
    daemon = True

    def __init__(self, get_state, emit, interval: float = 1.6):
        super().__init__(name="copilot-watcher")
        self.get_state = get_state      # () -> dict(project=Path|None, enabled=bool, triggers=dict)
        self.emit = emit                # (event: dict) -> None
        self.interval = interval
        self._stop = threading.Event()

        self._script_mtimes: dict[str, float] = {}
        self._last_playing: bool | None = None
        self._last_error_sig: str = ""
        self._primed = False
        self._tick_n = 0

    def stop(self) -> None:
        self._stop.set()

    def run(self) -> None:
        while not self._stop.is_set():
            try:
                self._tick()
            except Exception:
                pass
            self._stop.wait(self.interval)

    # ------------------------------------------------------------------

    def _tick(self) -> None:
        self._tick_n += 1
        st = self.get_state() or {}
        project: Path | None = st.get("project")
        triggers = st.get("triggers") or {}
        if not project or not Path(project).exists():
            self._primed = False
            return

        project = Path(project)
        pending: list[dict] = []

        # ---- Play 模式变化
        b = unity.read_bridge_state(project)
        playing = bool((b or {}).get("isPlaying"))
        if self._primed and triggers.get("on_play_start", True):
            if self._last_playing is False and playing is True:
                pending.append({"type": "play_start", "label": "进入 Play 模式"})
            elif self._last_playing is True and playing is False:
                pending.append({"type": "play_stop", "label": "退出 Play 模式"})
        self._last_playing = playing if b else self._last_playing

        # ---- 脚本改动（全量 walk Assets，降到约 5 秒一次）
        if triggers.get("on_script_save", True) and self._tick_n % 3 == 1:
            changed = self._scan_scripts(project)
            if self._primed:
                for f in changed[:3]:
                    pending.append({"type": "script_save", "label": f"保存了 {f}", "file": f})

        # ---- 编译错误（要读日志尾部，约 3 秒一次）
        if triggers.get("on_compile_error", True) and self._tick_n % 2 == 0:
            errs = unity.compile_errors(project, max_items=6)
            sig = "|".join(f"{e['file']}:{e['line']}:{e['code']}" for e in errs)
            if self._primed and sig and sig != self._last_error_sig:
                n = len(errs)
                pending.append({"type": "compile_error",
                                "label": f"编译出现 {n} 个问题",
                                "errors": errs[:4]})
            self._last_error_sig = sig

        self._primed = True

        if pending:
            # 合并短时间内的多个事件，避免连存 5 个文件触发 5 次模型调用
            merged = self._merge(pending)
            if merged:
                self.emit(merged)

    def _scan_scripts(self, project: Path) -> list[str]:
        changed: list[str] = []
        for s in context.scan_scripts(project, limit_minutes=30):
            prev = self._script_mtimes.get(s.path)
            if prev is None:
                self._script_mtimes[s.path] = s.mtime
                continue
            if s.mtime > prev + 0.5:
                self._script_mtimes[s.path] = s.mtime
                changed.append(s.path)
        # 防止字典无限增长
        if len(self._script_mtimes) > 4000:
            keep = dict(list(self._script_mtimes.items())[-2000:])
            self._script_mtimes = keep
        return changed

    def _merge(self, events: list[dict]) -> dict:
        """把一批事件压成一个语义化的触发原因。"""
        types = {e["type"] for e in events}
        if "compile_error" in types:
            e = next(x for x in events if x["type"] == "compile_error")
            return {"reason": "compile_error", "label": e["label"], "detail": e}
        if "play_stop" in types:
            return {"reason": "play_stop", "label": "刚退出 Play 模式"}
        if "play_start" in types:
            return {"reason": "play_start", "label": "进入 Play 模式"}
        files = [e.get("file") for e in events if e["type"] == "script_save"]
        files = [f for f in files if f]
        if files:
            label = files[0] if len(files) == 1 else f"{files[0]} 等 {len(files)} 个脚本"
            return {"reason": "script_save", "label": label, "files": files}
        return {"reason": "generic", "label": "状态变化"}
