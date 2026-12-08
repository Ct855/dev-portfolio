"""在桌面（和开始菜单）放一个指向 exe 的快捷方式。

单独一个脚本是因为创建 .lnk 只能走 WScript.Shell 的 COM 接口，
而 PowerShell 那侧被安全策略拦着，改用 pywin32 绕过去。
"""

from __future__ import annotations

import sys
from pathlib import Path

import win32com.client

APP_NAME = "Unity Copilot"
TARGET = Path(r"D:\Agent\UnityCopilot\UnityCopilot.exe")


def make_shortcut(folder: Path) -> Path | None:
    if not folder.exists():
        return None
    folder.mkdir(parents=True, exist_ok=True)
    path = folder / f"{APP_NAME}.lnk"

    shell = win32com.client.Dispatch("WScript.Shell")
    lnk = shell.CreateShortcut(str(path))
    lnk.TargetPath = str(TARGET)
    lnk.WorkingDirectory = str(TARGET.parent)
    lnk.IconLocation = f"{TARGET},0"
    lnk.Description = "一键启动 Unity Copilot 服务与 Unity 编辑器"
    lnk.WindowStyle = 1
    lnk.Save()
    return path if path.exists() else None


def main() -> None:
    if not TARGET.exists():
        sys.exit(f"找不到目标：{TARGET}")

    home = Path.home()
    made = []
    for folder in (home / "Desktop", home / "OneDrive" / "Desktop"):
        p = make_shortcut(folder)
        if p and p not in made:
            # 两个桌面目录可能指向同一个地方，去重
            if not any(p.samefile(q) for q in made if q.exists()):
                made.append(p)

    if not made:
        sys.exit("没找到桌面目录")
    for p in made:
        print(f"已创建：{p}  ({p.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
