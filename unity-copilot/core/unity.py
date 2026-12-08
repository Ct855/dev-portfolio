"""Unity 集成：找编辑器、启项目、判断运行状态。

这里刻意不碰 Unity 的任何内部文件格式（.unity/.prefab 的 YAML），
因为那些格式不稳定且容易把 Agent 引向错误结论。
状态一律来自两处：
1. 窗口标题（可信度中：能确认项目开着，不能确认是否 Play 中）
2. 项目里的桥接脚本写的 state.json（可信度高：直接问编辑器自己）
"""

from __future__ import annotations

import ctypes
import json
import os
import re
import shutil
import subprocess
import sys
from ctypes import wintypes as w
from dataclasses import dataclass
from pathlib import Path

from . import capture

IS_WINDOWS = sys.platform.startswith("win")


# ---------------------------------------------------------------- 编辑器发现

def _hub_paths() -> list[Path]:
    """Unity Hub 的编辑器安装位置。"""
    out: list[Path] = []
    appdata = os.environ.get("APPDATA", "")
    if appdata:
        hub = Path(appdata) / "UnityHub"
        for name in ("secondaryInstallPath.json", "editors.json"):
            f = hub / name
            if not f.exists():
                continue
            try:
                txt = f.read_text(encoding="utf-8", errors="replace").strip()
            except Exception:
                continue
            if not txt:
                continue
            if name == "secondaryInstallPath.json":
                try:
                    p = json.loads(txt)
                    if isinstance(p, str) and p:
                        out.append(Path(p))
                except Exception:
                    if txt.startswith('"'):
                        out.append(Path(txt.strip('"')))
            else:
                # editors.json 结构随 Hub 版本变化，粗暴匹配所有盘符路径
                for m in re.finditer(r'"([A-Za-z]:[\\/][^"]{3,})"', txt):
                    out.append(Path(m.group(1)))
    return out


def discover_editors() -> list[dict]:
    """扫描本机所有 Unity 编辑器，返回 [{version, exe}]，新的在前。"""
    roots: list[Path] = []
    roots += _hub_paths()
    roots += [Path("C:/Program Files/Unity/Hub/Editor"),
              Path("C:/Program Files/Unity"),
              Path("D:/unityhub"), Path("D:/Unity"), Path("D:/UnityHub"),
              Path("E:/unityhub"), Path("E:/Unity")]

    found: dict[str, str] = {}

    def _consider(ver: str, exe: Path) -> None:
        if exe.exists() and ver not in found:
            found[ver] = str(exe)

    for root in roots:
        try:
            if not root.exists():
                continue
        except Exception:
            continue
        # 形如 <root>/2022.3.62f3c1/Editor/Unity.exe
        for child in _safe_iterdir(root):
            exe = child / "Editor" / "Unity.exe"
            if exe.exists():
                _consider(child.name, exe)
        # root 本身就是版本目录
        exe = root / "Editor" / "Unity.exe"
        if exe.exists():
            _consider(root.name, exe)
        # root/Editor/Unity.exe（直接安装在 Unity 目录）
        exe = root / "Unity.exe"
        if exe.exists():
            _consider(root.name, exe)

    items = [{"version": v, "exe": e} for v, e in found.items()]
    items.sort(key=lambda x: _ver_key(x["version"]), reverse=True)
    return items


def _safe_iterdir(p: Path):
    try:
        return [x for x in p.iterdir() if x.is_dir()]
    except Exception:
        return []


def _ver_key(v: str):
    nums = re.findall(r"\d+", v)
    return tuple(int(x) for x in nums[:4]) if nums else (0,)


def pick_editor(project_version: str | None, editors: list[dict]) -> str | None:
    """优先选与项目版本完全一致的编辑器，否则最新版。"""
    if not editors:
        return None
    if project_version:
        for e in editors:
            if e["version"] == project_version:
                return e["exe"]
        # 主版本号相同（2022.3.x）也接受
        major = ".".join(project_version.split(".")[:2])
        for e in editors:
            if e["version"].startswith(major + "."):
                return e["exe"]
    return editors[0]["exe"]


# ---------------------------------------------------------------- 项目信息

def read_project_version(project: Path) -> str | None:
    f = project / "ProjectSettings" / "ProjectVersion.txt"
    if not f.exists():
        return None
    try:
        for line in f.read_text(encoding="utf-8", errors="replace").splitlines():
            if line.startswith("m_EditorVersion:"):
                return line.split(":", 1)[1].strip()
    except Exception:
        pass
    return None


def inspect_project(path_str: str) -> dict:
    p = Path(path_str).expanduser()
    if not p.exists():
        raise ValueError("路径不存在")
    if not (p / "ProjectSettings").exists():
        raise ValueError("不是 Unity 项目（缺 ProjectSettings 目录）")

    version = read_project_version(p)
    editors = discover_editors()
    best = pick_editor(version, editors)

    inputsys = False
    manifest = p / "Packages" / "manifest.json"
    if manifest.exists():
        try:
            m = json.loads(manifest.read_text(encoding="utf-8", errors="replace"))
            deps = m.get("dependencies", {})
            inputsys = any("inputsystem" in k for k in deps)
        except Exception:
            pass

    return {
        "path": str(p),
        "name": p.name,
        "version": version,
        "editor": best,
        "editors": editors,
        "version_match": bool(version and best and version in best),
        "has_inputsystem": inputsys,
        "has_bridge": (p / ".unity-copilot" / "state.json").exists()
                      or (p / "Assets" / "Editor" / "UnityCopilotBridge.cs").exists(),
        "console_log": str(editor_log_path()) if editor_log_path() else None,
    }


# ---------------------------------------------------------------- 进程/窗口

def find_open_unity(project: Path | None = None) -> dict | None:
    """找已打开的 Unity 编辑器窗口。"""
    win = capture.find_unity_window(project.name if project else None)
    if not win:
        return None
    return win.to_dict()


_proc_cache: dict = {"ts": 0.0, "list": []}


def unity_processes(ttl: float = 8.0) -> list[dict]:
    """列出 Unity 进程（含命令行），用于判断项目是否被占用。

    PowerShell 起步就要 0.5-2 秒，而 /api/state 每 3 秒被轮询一次。
    不加缓存会把接口拖到超时，所以这里缓存 8 秒。
    """
    import time as _t
    now = _t.time()
    if now - _proc_cache["ts"] < ttl:
        return _proc_cache["list"]

    if not IS_WINDOWS:
        _proc_cache.update(ts=now, list=[])
        return []

    ps = shutil.which("powershell") or shutil.which("pwsh")
    if not ps:
        _proc_cache.update(ts=now, list=[])
        return []

    script = (
        "Get-CimInstance Win32_Process -Filter \"Name='Unity.exe'\" | "
        "Select-Object ProcessId,CommandLine | ConvertTo-Json -Compress"
    )
    out_list: list[dict] = []
    try:
        r = subprocess.run([ps, "-NoProfile", "-NonInteractive", "-Command", script],
                           capture_output=True, text=True, timeout=6,
                           creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        out = (r.stdout or "").strip()
        if out:
            data = json.loads(out)
            if isinstance(data, dict):
                data = [data]
            out_list = [{"pid": d.get("ProcessId"), "cmd": d.get("CommandLine") or ""}
                        for d in data]
    except Exception:
        out_list = []

    _proc_cache.update(ts=now, list=out_list)
    return out_list


def unity_pids_native() -> list[int]:
    """直接问内核要 Unity.exe 的 PID，不启 PowerShell。

    PowerShell 首次调用偶尔要 2-6 秒甚至超时，返回空列表后我们就会误判
    "没打开" 而再拉一个 Unity，把用户正在用的那个挤掉。这个版本是纯 ctypes，
    毫秒级且不会失败。
    """
    if not IS_WINDOWS:
        return []
    TH32CS_SNAPPROCESS = 0x00000002

    class PROCESSENTRY32W(ctypes.Structure):
        _fields_ = [
            ("dwSize", w.DWORD), ("cntUsage", w.DWORD),
            ("th32ProcessID", w.DWORD), ("th32DefaultHeapID", ctypes.c_void_p),
            ("th32ModuleID", w.DWORD), ("cntThreads", w.DWORD),
            ("th32ParentProcessID", w.DWORD), ("pcPriClassBase", ctypes.c_long),
            ("dwFlags", w.DWORD), ("szExeFile", w.WCHAR * 260),
        ]

    k32 = ctypes.WinDLL("kernel32", use_last_error=True)
    snap = k32.CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0)
    if snap == -1 or not snap:
        return []
    pids: list[int] = []
    try:
        pe = PROCESSENTRY32W()
        pe.dwSize = ctypes.sizeof(PROCESSENTRY32W)
        ok = k32.Process32FirstW(snap, ctypes.byref(pe))
        while ok:
            if (pe.szExeFile or "").lower() == "unity.exe":
                pids.append(int(pe.th32ProcessID))
            ok = k32.Process32NextW(snap, ctypes.byref(pe))
    finally:
        k32.CloseHandle(snap)
    return pids


def project_in_use(project: Path) -> dict:
    """判断项目是否已被 Unity 打开（避免第二个实例抢锁）。

    顺序很重要：先查窗口（毫秒级），再查进程（可能要启动 PowerShell）。
    反过来的话每次状态轮询都要等 PowerShell。
    """
    win = capture.find_unity_window(project.name)
    if win:
        return {"in_use": True, "pid": win.pid, "mode": "editor"}

    target = str(project).replace("/", "\\").lower()
    for proc in unity_processes():
        cmd = (proc.get("cmd") or "").replace("/", "\\").lower()
        if "-projectpath" in cmd and target in cmd:
            return {"in_use": True, "pid": proc["pid"],
                    "mode": "batchmode" if "-batchmode" in cmd else "editor"}

    # 查不到命令行（PowerShell 超时/还没起来）但确实有 Unity.exe 在跑：
    # 这时按"可能正在加载这个项目"处理，宁可少启动一次也不要抢锁。
    pids = unity_pids_native()
    if pids:
        return {"in_use": True, "pid": pids[0], "mode": "unknown",
                "note": "有 Unity 进程但读不到命令行，按已打开处理"}
    return {"in_use": False}


def launch_editor(exe: str, project: Path) -> dict:
    """启动 Unity 编辑器打开项目。

    关掉本应用不应该连带关掉 Unity，用户可能还想继续在编辑器里工作。
    但在某些宿主环境里（IDE 的终端、任务调度器）父进程被放在一个 Job 对象里，
    子进程会被 Job 一起回收，DETACHED_PROCESS 挡不住。
    所以先尝试 CREATE_BREAKAWAY_FROM_JOB 真正脱离，失败再退回普通方式。
    """
    if not Path(exe).exists():
        raise ValueError(f"编辑器不存在：{exe}")

    base_flags = 0
    if IS_WINDOWS:
        base_flags = (getattr(subprocess, "DETACHED_PROCESS", 0x00000008)
                      | getattr(subprocess, "CREATE_NEW_PROCESS_GROUP", 0x00000200))
    BREAKAWAY = 0x01000000

    attempts = [base_flags | BREAKAWAY, base_flags] if IS_WINDOWS else [base_flags]
    last_err: Exception | None = None
    for flags in attempts:
        try:
            proc = subprocess.Popen(
                [exe, "-projectPath", str(project)],
                cwd=str(project), close_fds=True, creationflags=flags,
            )
            return {"pid": proc.pid, "exe": exe, "project": str(project)}
        except OSError as e:
            last_err = e
            continue
    raise ValueError(f"启动 Unity 失败：{last_err}")


def wait_for_window(project_name: str, timeout_s: float = 180.0) -> dict | None:
    import time
    end = time.time() + timeout_s
    while time.time() < end:
        win = capture.find_unity_window(project_name)
        if win:
            return win.to_dict()
        time.sleep(1.5)
    return None


# ---------------------------------------------------------------- 日志

def editor_log_path() -> Path | None:
    if not IS_WINDOWS:
        return None
    local = os.environ.get("LOCALAPPDATA")
    if not local:
        return None
    p = Path(local) / "Unity" / "Editor" / "Editor.log"
    return p if p.exists() else None


_ERROR_RE = re.compile(
    r"^(?P<file>[^:]+\.cs)\((?P<line>\d+),(?P<col>\d+)\):\s*(?P<kind>error|warning)\s+"
    r"(?P<code>CS\d+):\s*(?P<msg>.+)$")


def compile_errors(project: Path, max_items: int = 8) -> list[dict]:
    """从 Editor.log 尾部抓编译错误。

    只在“刚编译完”这个窗口期有意义，因此配合 mtime 判断新鲜度。
    """
    log = editor_log_path()
    if not log:
        return []
    try:
        size = log.stat().st_size
        with open(log, "rb") as f:
            f.seek(max(0, size - 400_000))
            tail = f.read().decode("utf-8", "replace")
    except Exception:
        return []

    out: list[dict] = []
    seen: set[str] = set()
    proj_prefix = str(project).replace("\\", "/").lower()
    for line in reversed(tail.splitlines()):
        m = _ERROR_RE.match(line.strip())
        if not m:
            continue
        f_ = m.group("file").strip()
        key = f"{f_}:{m.group('line')}:{m.group('code')}"
        if key in seen:
            continue
        seen.add(key)
        # 只留本项目内的文件
        if proj_prefix and "/assets/" not in f_.replace("\\", "/").lower() \
                and not f_.lower().startswith("assets"):
            continue
        out.append({
            "file": f_, "line": int(m.group("line")),
            "kind": m.group("kind"), "code": m.group("code"),
            "message": m.group("msg").strip()[:300],
        })
        if len(out) >= max_items:
            break
    out.reverse()
    return out


# ---------------------------------------------------------------- 桥接状态

def read_bridge_state(project: Path) -> dict | None:
    """读 Unity 侧桥接脚本写的状态快照。"""
    f = project / ".unity-copilot" / "state.json"
    if not f.exists():
        return None
    try:
        if f.stat().st_size == 0:
            return None
        data = json.loads(f.read_text(encoding="utf-8", errors="replace"))
        data["_mtime"] = f.stat().st_mtime
        return data
    except Exception:
        return None
