"""运行期路径解析。

源码运行时，「资源」和「数据」都在项目根；PyInstaller 打成单文件 exe 后，
web/、bridge/ 这些只读资源被解压到临时目录（sys._MEIPASS），而 config.json
和 data/ 必须留在 exe 旁边 —— 写进临时目录的话，进程一退就全没了，
用户会以为"每次打开都要重新配置"。

所以这里把两件事分开：
  RESOURCE_DIR —— 只读资源，打包后在 _MEIPASS
  APP_DIR      —— 可写数据，打包后是 exe 所在目录
"""

from __future__ import annotations

import sys
from pathlib import Path


def is_frozen() -> bool:
    """是否运行在 PyInstaller 打出的可执行文件里。"""
    return bool(getattr(sys, "frozen", False))


def _resource_dir() -> Path:
    if is_frozen():
        inner = getattr(sys, "_MEIPASS", None)
        if inner:
            return Path(inner)
        return Path(sys.executable).resolve().parent
    return Path(__file__).resolve().parent.parent


def _app_dir() -> Path:
    if is_frozen():
        return Path(sys.executable).resolve().parent
    return Path(__file__).resolve().parent.parent


RESOURCE_DIR = _resource_dir()
APP_DIR = _app_dir()

WEB_DIR = RESOURCE_DIR / "web"
BRIDGE_DIR = RESOURCE_DIR / "bridge"
DATA_DIR = APP_DIR / "data"
CONFIG_PATH = APP_DIR / "config.json"

# 单实例握手：第二个进程读这里拿到端口，然后只负责把窗口叫到前面
PORT_FILE = DATA_DIR / "port.txt"
# 无控制台运行时，print 的去处（出错时用户能翻到）
LOG_PATH = DATA_DIR / "app.log"
