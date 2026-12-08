"""「双击一个图标」→「服务 + 编辑器 + 应用窗口」的启动调度。

打包成 exe 之后用户不再有控制台，所以这里要自己解决三件事：

1. 单实例。用户会连点两下图标，第二份不能再起一个服务、再抢一次 Unity
   的项目锁。用命名互斥体做判断，第二个进程只负责把窗口叫到前面。
2. 独立窗口。走 Chromium 的 --app= 模式：没有地址栏和标签栏，任务栏上是
   自己的图标，观感就是个桌面应用；顺便给一个独立的 user-data-dir，
   免得和用户正在用的浏览器互相干扰。
3. 日志。--noconsole 时 sys.stdout / sys.stderr 都是 None，任何 print 都会
   抛异常。启动阶段就把它们接到 data/app.log。
"""

from __future__ import annotations

import ctypes
import os
import socket
import subprocess
import sys
import time
import webbrowser
from pathlib import Path

from . import paths

MUTEX_NAME = "Local\\UnityCopilot_9F3A61C2_SingleInstance"


def _mutex_name() -> str:
    """常规情况下就是 MUTEX_NAME。

    UC_INSTANCE 用来在开发/自测时开第二份：单实例保护是按互斥体名做的，
    想同时跑一个在用的版本和一个待测版本，只能让名字不同，
    否则第二份会以为"已经有实例在跑"直接退出（实测把它当成崩溃排查了半小时）。
    """
    suffix = os.environ.get("UC_INSTANCE") or ""
    return f"{MUTEX_NAME}_{suffix}" if suffix else MUTEX_NAME
ERROR_ALREADY_EXISTS = 183

EDGE_PATHS = [
    r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
    r"C:\Program Files\Microsoft\Edge\Application\msedge.exe",
]
CHROME_PATHS = [
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe",
]


# ---------------------------------------------------------------- 日志

class _Tee:
    """同时写原流和文件；原流为 None（无控制台）时自动跳过。"""

    def __init__(self, *streams):
        self.streams = [s for s in streams if s is not None]

    def write(self, text):
        for s in self.streams:
            try:
                s.write(text)
                s.flush()
            except Exception:
                pass

    def flush(self):
        for s in self.streams:
            try:
                s.flush()
            except Exception:
                pass

    def isatty(self):
        return False


def setup_logging() -> None:
    paths.DATA_DIR.mkdir(parents=True, exist_ok=True)
    try:
        fh = open(paths.LOG_PATH, "a", encoding="utf-8", buffering=1)
    except Exception:
        return
    # 日志超过 2MB 就轮转一次，避免长期使用无限增长
    try:
        if paths.LOG_PATH.exists() and paths.LOG_PATH.stat().st_size > 2 * 1024 * 1024:
            fh.close()
            paths.LOG_PATH.replace(paths.LOG_PATH.with_suffix(".log.old"))
            fh = open(paths.LOG_PATH, "a", encoding="utf-8", buffering=1)
    except Exception:
        pass
    sys.stdout = _Tee(sys.stdout, fh)
    sys.stderr = _Tee(sys.stderr, fh)
    if paths.is_frozen():
        # exe 里别再往终端写：控制台是 GBK，日志是 UTF-8，混着看全是乱码
        sys.stdout = fh
        sys.stderr = fh


# ---------------------------------------------------------------- 单实例

def cleanup_stale_exe() -> None:
    """清掉上次热替换留下的 .old。

    打包时如果程序正开着，Windows 不允许覆盖 exe，只能把它改名腾出位置。
    等旧进程退出，这个名字就没用了 —— 启动时顺手删掉，别留十几兆垃圾。
    """
    if not paths.is_frozen():
        return
    try:
        exe = Path(sys.executable).resolve()
        stale = exe.parent / (exe.name + ".old")
        if stale.exists():
            stale.unlink()
    except OSError:
        pass


def acquire_single_instance():
    """拿到互斥体返回句柄；已有实例在跑返回 None。"""
    try:
        k32 = ctypes.windll.kernel32
        handle = k32.CreateMutexW(None, False, _mutex_name())
        if not handle:
            return None
        if k32.GetLastError() == ERROR_ALREADY_EXISTS:
            k32.CloseHandle(handle)
            return None
        return handle
    except Exception:
        # 非 Windows 或调用失败：退化为不做单实例保护，总比起不来强
        return 1


def release_single_instance(handle) -> None:
    try:
        if handle and handle != 1:
            ctypes.windll.kernel32.CloseHandle(handle)
    except Exception:
        pass


# ---------------------------------------------------------------- 端口握手

def write_port(port: int) -> None:
    try:
        paths.DATA_DIR.mkdir(parents=True, exist_ok=True)
        paths.PORT_FILE.write_text(str(port), encoding="utf-8")
    except Exception:
        pass


def read_port() -> int:
    try:
        return int(paths.PORT_FILE.read_text(encoding="utf-8").strip())
    except Exception:
        return 0


def service_alive(port: int) -> bool:
    if not port:
        return False
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
            s.settimeout(0.4)
            return s.connect_ex(("127.0.0.1", port)) == 0
    except Exception:
        return False


def is_our_service(port: int) -> bool:
    """端口在监听 ≠ 是我们的服务，还要问一句它叫什么。"""
    if not service_alive(port):
        return False
    try:
        import json as _json
        import urllib.request
        url = f"http://127.0.0.1:{port}/api/ping"
        with urllib.request.urlopen(url, timeout=0.8) as r:
            return _json.loads(r.read().decode("utf-8")).get("app") == "unity-copilot"
    except Exception:
        return False


# ---------------------------------------------------------------- 浏览器

def _from_registry(filename: str) -> Path | None:
    try:
        import winreg
    except Exception:
        return None
    sub = rf"SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\{filename}"
    for root in (winreg.HKEY_LOCAL_MACHINE, winreg.HKEY_CURRENT_USER):
        for view in (winreg.KEY_WOW64_64KEY, winreg.KEY_WOW64_32KEY):
            try:
                with winreg.OpenKey(root, sub, 0, winreg.KEY_READ | view) as k:
                    val = winreg.QueryValue(k, None)
                    if val and Path(val).exists():
                        return Path(val)
            except OSError:
                continue
    return None


def find_browser() -> Path | None:
    """优先 Edge（Windows 必装），退 Chrome。"""
    for exe in ("msedge.exe", "chrome.exe"):
        p = _from_registry(exe)
        if p:
            return p
    for p in EDGE_PATHS + CHROME_PATHS:
        if Path(p).exists():
            return Path(p)
    return None


def _screen_size() -> tuple[int, int]:
    try:
        u = ctypes.windll.user32
        return int(u.GetSystemMetrics(0)), int(u.GetSystemMetrics(1))
    except Exception:
        return 1920, 1080


def profile_dir() -> Path:
    base = os.environ.get("LOCALAPPDATA") or str(Path.home())
    return Path(base) / "UnityCopilot" / "window"


def _work_area() -> tuple[int, int, int, int]:
    """可用桌面区域（已扣掉任务栏）。"""
    try:
        from ctypes import wintypes
        rect = wintypes.RECT()
        SPI_GETWORKAREA = 0x0030
        if ctypes.windll.user32.SystemParametersInfoW(
                SPI_GETWORKAREA, 0, ctypes.byref(rect), 0):
            return rect.left, rect.top, rect.right, rect.bottom
    except Exception:
        pass
    sw, sh = _screen_size()
    return 0, 0, sw, sh - 48


def fit_window(title: str, timeout: float = 10.0, ratio: float = 0.94) -> bool:
    """把窗口摆正。

    Edge 对 --app 窗口不一定听 --window-size（实测给了 1560x928 却开了
    1929x1089，底下压着任务栏）。所以等它出来之后自己算一遍位置。
    """
    from . import capture

    SWP_NOZORDER = 0x0004
    SWP_NOACTIVATE = 0x0010
    user32 = ctypes.windll.user32

    deadline = time.time() + timeout
    while time.time() < deadline:
        try:
            for w in capture.list_windows():
                if w.title.strip() != title:
                    continue
                l, t, r, b = _work_area()
                avail_w, avail_h = r - l, b - t
                width = int(avail_w * ratio)
                height = int(avail_h * ratio)
                x = l + (avail_w - width) // 2
                y = t + (avail_h - height) // 2
                user32.SetWindowPos(w.hwnd, 0, x, y, width, height,
                                    SWP_NOZORDER | SWP_NOACTIVATE)
                return True
        except Exception:
            pass
        time.sleep(0.25)
    return False


def open_app_window(url: str) -> str:
    """打开独立应用窗口；返回用了哪种方式（app / browser）。"""
    exe = find_browser()
    if not exe:
        webbrowser.open(url)
        return "browser"

    sw, sh = _screen_size()
    width = max(1120, min(1560, int(sw * 0.82)))
    height = max(720, min(1020, int(sh * 0.86)))

    prof = profile_dir()
    try:
        prof.mkdir(parents=True, exist_ok=True)
    except Exception:
        prof = None

    args = [
        str(exe),
        f"--app={url}",
        f"--window-size={width},{height}",
        "--no-first-run",
        "--no-default-browser-check",
        "--disable-features=Translate,MediaRouter",
        "--disable-sync",
        "--no-service-autorun",
    ]
    if prof:
        args.append(f"--user-data-dir={prof}")

    flags = getattr(subprocess, "DETACHED_PROCESS", 0x00000008) | \
        getattr(subprocess, "CREATE_NEW_PROCESS_GROUP", 0x00000200)
    try:
        subprocess.Popen(args, creationflags=flags, close_fds=True)
        # Edge 常常不认 --window-size，等窗口出来后自己摆一遍
        import threading
        threading.Thread(target=fit_window, args=("Unity Copilot",),
                         daemon=True).start()
        return "app"
    except Exception:
        webbrowser.open(url)
        return "browser"
