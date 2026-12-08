"""把源码打成「双击就能跑」的单文件 exe。

    python build.py            # 打包 + 组装发布目录
    python build.py --dirty    # 增量打包（不 --clean，调试用）

产物：
    dist/UnityCopilot.exe                    单文件，约 20MB
    ../UnityCopilot/UnityCopilot.exe         发布目录（连带 config.json）

为什么要单独组装发布目录：onefile 的 exe 会把 config.json 和 data/ 写在
自己旁边，散落在 dist/ 里不合适；集中到一个目录，用户复制整个文件夹就能走。
"""

from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
PY = ROOT / ".build-venv" / "Scripts" / "python.exe"
DIST = ROOT / "dist"
BUILD = ROOT / "build"
ICON = ROOT / "assets" / "app.ico"
APP_NAME = "UnityCopilot"
RELEASE = ROOT.parent / APP_NAME

README_TEXT = """Unity Copilot
==================================================

【怎么用】
双击「UnityCopilot.exe」，或者桌面上的同名快捷方式。一次点击做完三件事：

  1. 起本地服务
  2. 弹出独立窗口 —— 没有地址栏和标签页，任务栏上是自己的图标
  3. 拉起 Unity 打开你的项目；已经在跑就直接用，不会再开一个

【让它读懂你的项目】
先写几行项目认知：设置 → 项目认知 → 项目说明。说清这是什么游戏、
哪些做法是你故意的。它会连同整个项目的源码一起读。

它说某处是 bug、但其实是你故意的时候，点建议卡片底下的「这是设计」，
写一句原因，就记进项目档案，以后不会再提。
档案存在 项目根\\.unity-copilot\\brief.md，可以直接用记事本改。

【怎么退出】
点界面右上角的电源图标（齿轮右边那个）。

关窗口不算退出：服务还在后台跑着，下次点图标是秒开。
要彻底关掉，用电源按钮，或任务管理器结束 UnityCopilot.exe。

【连点两下会怎样】
不会起第二份服务，也不会重复拉 Unity —— 第二个进程只把窗口叫到前面就退出。

【文件说明】
UnityCopilot.exe    程序本体，单文件
config.json         项目路径、模型 Key（都能在界面里改）
data\\app.log        运行日志，出问题先看这里
data\\history.json   建议历史

【搬走 / 换机器】
整个文件夹复制走就行。config.json 里存的是绝对路径，
项目换位置了在界面里重新选一次即可。
"""


def check_env() -> Path:
    py = PY if PY.exists() else Path(sys.executable)
    r = subprocess.run([str(py), "-c", "import PyInstaller, PIL"],
                       capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit(f"打包环境不完整（缺 PyInstaller 或 Pillow）：\n{r.stderr}\n"
                 f"先跑： {py} -m pip install pyinstaller pillow")
    return py


def build(py: Path, dirty: bool) -> Path:
    args = [
        str(py), "-m", "PyInstaller",
        "--noconfirm",
        "--onefile",
        "--noconsole",
        "--name", APP_NAME,
        "--icon", str(ICON),
        # 只读资源打进 exe；config/data 会自动落在 exe 旁边
        "--add-data", f"{ROOT / 'web'};web",
        "--add-data", f"{ROOT / 'bridge'};bridge",
        # 这几样一个都用不上，剔掉能省几 MB
        "--exclude-module", "tkinter",
        "--exclude-module", "unittest",
        "--exclude-module", "pydoc_data",
        "--exclude-module", "pytest",
        "--distpath", str(DIST),
        "--workpath", str(BUILD),
        "--specpath", str(BUILD),
        str(ROOT / "app.py"),
    ]
    if not dirty:
        args.insert(3, "--clean")

    print("→ 正在打包，首次约 1 分钟…", flush=True)
    r = subprocess.run(args, cwd=str(ROOT))
    if r.returncode != 0:
        sys.exit("打包失败，看上面的 PyInstaller 输出")

    out = DIST / f"{APP_NAME}.exe"
    if not out.exists():
        sys.exit("没找到产物，打包异常")
    return out


def assemble(exe: Path) -> Path:
    """把 exe 摆进发布目录，配置只在首次放一份。"""
    RELEASE.mkdir(parents=True, exist_ok=True)
    target = RELEASE / f"{APP_NAME}.exe"
    stale = RELEASE / f"{APP_NAME}.exe.old"

    # 直接用覆盖来试，不要事先"探测能不能写" —— Windows 上正在运行的 exe
    # 允许改名却不允许覆盖，任何基于改名的探测都会误判成"可写"。
    # 覆盖失败就说明它在跑：把旧文件挪开、新文件写到原位。用户下次点图标
    # 就是新版，当前进程继续用内存里的旧代码，界面不会突然消失。
    try:
        shutil.copy2(exe, target)
    except PermissionError:
        try:
            if stale.exists():
                stale.unlink()
        except OSError:
            pass
        try:
            target.rename(stale)
        except OSError:
            sys.exit(f"{target} 正在运行且无法替换，先在界面右上角点「退出」再打包")
        shutil.copy2(exe, target)
        print("  程序正在运行：新版本已就位，下次启动生效")

    cfg_src = ROOT / "config.json"
    cfg_dst = RELEASE / "config.json"
    if cfg_src.exists() and not cfg_dst.exists():
        shutil.copy2(cfg_src, cfg_dst)
        print(f"  首次部署：拷入 config.json")

    readme = RELEASE / "使用说明.txt"
    # 每次都重写：说明里提到的新功能（比如项目认知）不同步更新会误导用户
    readme.write_text(README_TEXT, encoding="utf-8")

    return target


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dirty", action="store_true", help="不清缓存，打包更快")
    args = ap.parse_args()

    if not ICON.exists():
        subprocess.run([str(PY if PY.exists() else sys.executable),
                        str(ROOT / "tools" / "make_icon.py")], check=False)

    py = check_env()
    exe = build(py, args.dirty)
    size_mb = exe.stat().st_size / 1024 / 1024
    target = assemble(exe)

    print(f"\n完成：{target}  ({size_mb:.1f} MB)")
    print(f"单文件产物：{exe}")


if __name__ == "__main__":
    main()
