"""Windows 窗口截图。

只在 Windows 上用 ctypes 调 GDI，不依赖 pywin32 / mss。
关键点：
1. 进程必须先声明 DPI 感知，否则在 125%/150% 缩放下 GetWindowRect 拿到的是逻辑坐标，
   截出来的图会被裁掉右下角。
2. Unity 编辑器是 D3D 渲染的窗口，纯 BitBlt 在现代 Windows 上可能得到全黑图。
   所以优先 PrintWindow(PW_RENDERFULLCONTENT)，它会让窗口自己把内容画到我们给的内存 DC，
   对 GPU 合成的窗口更可靠；失败或拿到纯色图再退回 BitBlt。
3. 只截目标窗口矩形，不截整个屏幕 —— 这是隐私边界，也是让模型注意力集中的手段。
"""

from __future__ import annotations

import ctypes
import io
from ctypes import wintypes as w
from dataclasses import dataclass

# ---------------------------------------------------------------- DPI

def _enable_dpi_awareness() -> None:
    try:
        # PROCESS_PER_MONITOR_DPI_AWARE
        ctypes.windll.shcore.SetProcessDpiAwareness(2)
    except Exception:
        try:
            ctypes.windll.user32.SetProcessDPIAware()
        except Exception:
            pass


_enable_dpi_awareness()

user32 = ctypes.WinDLL("user32", use_last_error=True)
gdi32 = ctypes.WinDLL("gdi32", use_last_error=True)

SRCCOPY = 0x00CC0020
DIB_RGB_COLORS = 0
BI_RGB = 0
PW_RENDERFULLCONTENT = 0x00000002
PW_CLIENTONLY = 0x00000001


class RECT(ctypes.Structure):
    _fields_ = [("left", w.LONG), ("top", w.LONG),
                ("right", w.LONG), ("bottom", w.LONG)]


class POINT(ctypes.Structure):
    _fields_ = [("x", w.LONG), ("y", w.LONG)]


class WINDOWPLACEMENT(ctypes.Structure):
    _fields_ = [("length", w.UINT), ("flags", w.UINT), ("showCmd", w.UINT),
                ("ptMinPosition", POINT), ("ptMaxPosition", POINT),
                ("rcNormalPosition", RECT)]


SW_SHOWMINIMIZED = 2
SW_SHOWMAXIMIZED = 3
SW_RESTORE = 9


class BITMAPINFOHEADER(ctypes.Structure):
    _fields_ = [
        ("biSize", w.DWORD), ("biWidth", w.LONG), ("biHeight", w.LONG),
        ("biPlanes", w.WORD), ("biBitCount", w.WORD), ("biCompression", w.DWORD),
        ("biSizeImage", w.DWORD), ("biXPelsPerMeter", w.LONG),
        ("biYPelsPerMeter", w.LONG), ("biClrUsed", w.DWORD),
        ("biClrImportant", w.DWORD),
    ]


class BITMAPINFO(ctypes.Structure):
    _fields_ = [("bmiHeader", BITMAPINFOHEADER), ("bmiColors", w.DWORD * 3)]


# 显式声明参数类型：64 位下不声明 HWND/HDC 会被截断成 int32，导致崩溃或空图
user32.GetWindowRect.argtypes = [w.HWND, ctypes.POINTER(RECT)]
user32.GetWindowRect.restype = w.BOOL
user32.GetWindowDC.argtypes = [w.HWND]
user32.GetWindowDC.restype = w.HDC
user32.GetDC.argtypes = [w.HWND]
user32.GetDC.restype = w.HDC
user32.ReleaseDC.argtypes = [w.HWND, w.HDC]
user32.IsWindowVisible.argtypes = [w.HWND]
user32.IsWindowVisible.restype = w.BOOL
user32.IsIconic.argtypes = [w.HWND]
user32.IsIconic.restype = w.BOOL
user32.GetWindowTextLengthW.argtypes = [w.HWND]
user32.GetWindowTextLengthW.restype = ctypes.c_int
user32.GetWindowTextW.argtypes = [w.HWND, w.LPWSTR, ctypes.c_int]
user32.GetWindowTextW.restype = ctypes.c_int
user32.GetClassNameW.argtypes = [w.HWND, w.LPWSTR, ctypes.c_int]
user32.GetClassNameW.restype = ctypes.c_int
user32.PrintWindow.argtypes = [w.HWND, w.HDC, w.UINT]
user32.PrintWindow.restype = w.BOOL
user32.GetSystemMetrics.argtypes = [ctypes.c_int]
user32.GetSystemMetrics.restype = ctypes.c_int

gdi32.CreateCompatibleDC.argtypes = [w.HDC]
gdi32.CreateCompatibleDC.restype = w.HDC
gdi32.CreateCompatibleBitmap.argtypes = [w.HDC, ctypes.c_int, ctypes.c_int]
gdi32.CreateCompatibleBitmap.restype = w.HBITMAP
gdi32.SelectObject.argtypes = [w.HDC, w.HGDIOBJ]
gdi32.SelectObject.restype = w.HGDIOBJ
gdi32.BitBlt.argtypes = [w.HDC, ctypes.c_int, ctypes.c_int, ctypes.c_int,
                         ctypes.c_int, w.HDC, ctypes.c_int, ctypes.c_int, w.DWORD]
gdi32.BitBlt.restype = w.BOOL
gdi32.GetDIBits.argtypes = [w.HDC, w.HBITMAP, w.UINT, w.UINT,
                            ctypes.c_void_p, ctypes.POINTER(BITMAPINFO), w.UINT]
gdi32.GetDIBits.restype = ctypes.c_int
gdi32.DeleteObject.argtypes = [w.HGDIOBJ]
gdi32.DeleteObject.restype = w.BOOL
gdi32.DeleteDC.argtypes = [w.HDC]
gdi32.DeleteDC.restype = w.BOOL


class CaptureError(RuntimeError):
    pass


@dataclass
class WindowInfo:
    hwnd: int
    title: str
    cls: str
    rect: tuple[int, int, int, int]  # left, top, width, height
    pid: int = 0
    # 最小化时 GetWindowRect 返回 (-25600,-25600) 这种屏幕外坐标、尺寸只剩 159x27，
    # 之前被 min_size 过滤掉，于是"Unity 明明在跑，工具却说没找到窗口"。
    minimized: bool = False

    @property
    def area(self) -> int:
        return self.rect[2] * self.rect[3]

    def to_dict(self) -> dict:
        return {
            "hwnd": self.hwnd, "title": self.title, "cls": self.cls,
            "width": self.rect[2], "height": self.rect[3],
            "left": self.rect[0], "top": self.rect[1], "pid": self.pid,
            "minimized": self.minimized,
        }


_WNDENUMPROC = ctypes.WINFUNCTYPE(w.BOOL, w.HWND, w.LPARAM)


def list_windows(*, visible_only: bool = True, min_size: int = 120) -> list[WindowInfo]:
    """枚举所有顶层窗口。"""
    out: list[WindowInfo] = []

    def _cb(hwnd, _lparam):
        try:
            if visible_only and not user32.IsWindowVisible(hwnd):
                return True
            n = user32.GetWindowTextLengthW(hwnd)
            if n <= 0:
                return True
            tbuf = ctypes.create_unicode_buffer(n + 1)
            user32.GetWindowTextW(hwnd, tbuf, n + 1)
            cbuf = ctypes.create_unicode_buffer(256)
            user32.GetClassNameW(hwnd, cbuf, 256)
            r = RECT()
            if not user32.GetWindowRect(hwnd, ctypes.byref(r)):
                return True
            ww, hh = r.right - r.left, r.bottom - r.top
            left, top = r.left, r.top
            minimized = bool(user32.IsIconic(hwnd))
            if minimized:
                # 最小化：坐标是屏幕外的 -25600，尺寸也不可信，取还原后的位置
                wp = WINDOWPLACEMENT()
                wp.length = ctypes.sizeof(WINDOWPLACEMENT)
                if user32.GetWindowPlacement(hwnd, ctypes.byref(wp)):
                    nr = wp.rcNormalPosition
                    ww, hh = nr.right - nr.left, nr.bottom - nr.top
                    left, top = nr.left, nr.top
                if ww < min_size or hh < min_size:
                    ww, hh = 1920, 1080      # 拿不到就按常见分辨率兜底
            elif ww < min_size or hh < min_size:
                return True
            pid = w.DWORD(0)
            user32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
            out.append(WindowInfo(int(hwnd), tbuf.value, cbuf.value,
                                  (left, top, ww, hh), int(pid.value), minimized))
        except Exception:
            pass
        return True

    user32.EnumWindows(_WNDENUMPROC(_cb), 0)
    out.sort(key=lambda x: x.area, reverse=True)
    return out


def restore_window(hwnd: int, *, foreground: bool = True) -> bool:
    """把最小化/在屏幕外的窗口还原并提到前台。

    最小化的窗口用 PrintWindow 截图通常只能拿到空图，所以截图前必须先还原。
    """
    try:
        if user32.IsIconic(hwnd):
            user32.ShowWindow(hwnd, SW_RESTORE)
        else:
            user32.ShowWindow(hwnd, SW_SHOW)
        if foreground:
            # 前台锁存在时 SetForegroundWindow 可能被拒，交给系统闪一下任务栏
            if not user32.SetForegroundWindow(hwnd):
                user32.FlashWindow(hwnd, True)
        return True
    except Exception:
        return False


def find_unity_splash() -> WindowInfo | None:
    """Unity 启动/重载期间只有这个窗口，标题是 "Loading..." / "Completing Domain"。"""
    for win in list_windows():
        if win.cls == "UnitySplashWindow":
            return win
    return None


def find_unity_window(project_name: str | None = None) -> WindowInfo | None:
    """找 Unity 编辑器主窗口。

    类名是 "Unity"（主窗口）。标题形如：
        `RPG - Main.unity - DEMO - Unity 2022.3.62f3c1 <DX11>`
        `Main.unity - RPG - Unity 2022.3.62f3c1 <DX11>`
    Unity Hub 的窗口类名不同，标题里带 "Unity Hub"，要排除。
    """
    cands: list[WindowInfo] = []
    for win in list_windows():
        title = win.title
        if "Unity Hub" in title:
            continue
        is_unity = win.cls == "Unity" or (
            " - Unity" in title and "Unity " in title
        )
        if not is_unity:
            continue
        # 排除一些已知的辅助窗口
        if title.startswith(("Unity Package Manager", "Unity - ", "Crash")):
            if win.cls != "Unity":
                continue
        cands.append(win)

    if not cands:
        return None
    if project_name:
        low = project_name.lower()
        for c in cands:
            if low in c.title.lower():
                return c
    return cands[0]


def _to_image(hwnd: int, *, use_client: bool = False):
    from PIL import Image

    if user32.IsIconic(hwnd):
        raise CaptureError("窗口已最小化，无法截取")
    r = RECT()
    if not user32.GetWindowRect(hwnd, ctypes.byref(r)):
        raise CaptureError("取窗口矩形失败")
    ww, hh = r.right - r.left, r.bottom - r.top
    if ww <= 0 or hh <= 0:
        raise CaptureError("窗口尺寸为 0")

    hdc_win = user32.GetWindowDC(hwnd)
    if not hdc_win:
        raise CaptureError("取窗口 DC 失败")
    mem = gdi32.CreateCompatibleDC(hdc_win)
    bmp = gdi32.CreateCompatibleBitmap(hdc_win, ww, hh)
    old = gdi32.SelectObject(mem, bmp)
    buf = None
    try:
        # 先试 PrintWindow：对 D3D / GPU 合成窗口更准
        pw_ok = bool(user32.PrintWindow(hwnd, mem,
                                        PW_RENDERFULLCONTENT))
        if not pw_ok:
            gdi32.BitBlt(mem, 0, 0, ww, hh, hdc_win, 0, 0, SRCCOPY)

        bi = BITMAPINFO()
        bi.bmiHeader.biSize = ctypes.sizeof(BITMAPINFOHEADER)
        bi.bmiHeader.biWidth = ww
        bi.bmiHeader.biHeight = -hh  # 负数 = 自上而下，省一次翻转
        bi.bmiHeader.biPlanes = 1
        bi.bmiHeader.biBitCount = 32
        bi.bmiHeader.biCompression = BI_RGB
        buf = ctypes.create_string_buffer(ww * hh * 4)
        got = gdi32.GetDIBits(mem, bmp, 0, hh, buf,
                              ctypes.byref(bi), DIB_RGB_COLORS)
        if got == 0:
            raise CaptureError("GetDIBits 失败")

        img = Image.frombuffer("RGBA", (ww, hh), buf, "raw", "BGRA", 0, 1)
        img = img.convert("RGB")

        # PrintWindow 在某些卡上会返回全黑，检测并回退
        if pw_ok and _is_blank(img):
            gdi32.BitBlt(mem, 0, 0, ww, hh, hdc_win, 0, 0, SRCCOPY)
            buf2 = ctypes.create_string_buffer(ww * hh * 4)
            gdi32.GetDIBits(mem, bmp, 0, hh, buf2,
                            ctypes.byref(bi), DIB_RGB_COLORS)
            img2 = Image.frombuffer("RGBA", (ww, hh), buf2, "raw",
                                    "BGRA", 0, 1).convert("RGB")
            if not _is_blank(img2):
                img = img2
        return img
    finally:
        if old:
            gdi32.SelectObject(mem, old)
        if bmp:
            gdi32.DeleteObject(bmp)
        if mem:
            gdi32.DeleteDC(mem)
        user32.ReleaseDC(hwnd, hdc_win)


def _is_blank(img) -> bool:
    """判断整图是否只有一种颜色（全黑/全白）。用缩略图采样，成本极低。"""
    try:
        small = img.resize((32, 32))
        ext = small.getextrema()  # 每通道 (min,max)
        return all(mx - mn < 4 for mn, mx in ext)
    except Exception:
        return False


def grab_window(hwnd: int) -> "object":
    return _to_image(hwnd)


def grab_fullscreen(monitor_index: int = 0):
    """抓整个主屏（用户明确要求全屏模式时才用）。"""
    from PIL import Image

    hdc_screen = user32.GetDC(0)
    if not hdc_screen:
        raise CaptureError("取屏幕 DC 失败")
    ww = user32.GetSystemMetrics(0)
    hh = user32.GetSystemMetrics(1)
    mem = gdi32.CreateCompatibleDC(hdc_screen)
    bmp = gdi32.CreateCompatibleBitmap(hdc_screen, ww, hh)
    old = gdi32.SelectObject(mem, bmp)
    try:
        if not gdi32.BitBlt(mem, 0, 0, ww, hh, hdc_screen, 0, 0, SRCCOPY):
            raise CaptureError("BitBlt 失败")
        bi = BITMAPINFO()
        bi.bmiHeader.biSize = ctypes.sizeof(BITMAPINFOHEADER)
        bi.bmiHeader.biWidth = ww
        bi.bmiHeader.biHeight = -hh
        bi.bmiHeader.biPlanes = 1
        bi.bmiHeader.biBitCount = 32
        bi.bmiHeader.biCompression = BI_RGB
        buf = ctypes.create_string_buffer(ww * hh * 4)
        gdi32.GetDIBits(mem, bmp, 0, hh, buf, ctypes.byref(bi), DIB_RGB_COLORS)
        return Image.frombuffer("RGBA", (ww, hh), buf, "raw",
                                "BGRA", 0, 1).convert("RGB")
    finally:
        if old:
            gdi32.SelectObject(mem, old)
        if bmp:
            gdi32.DeleteObject(bmp)
        if mem:
            gdi32.DeleteDC(mem)
        user32.ReleaseDC(0, hdc_screen)


def encode(img, max_edge: int = 1280, quality: int = 78) -> tuple[bytes, str, int, int]:
    """缩放到模型友好的尺寸并编码为 JPEG。

    1280 长边是经验值：再大，模型对文字的识别提升有限，但 token 线性上涨。
    1024 以下则会把 Inspector 里的字段名糊掉。
    """
    from PIL import Image

    ww, hh = img.size
    scale = min(1.0, max_edge / max(ww, hh))
    if scale < 1.0:
        img = img.resize((max(1, int(ww * scale)), max(1, int(hh * scale))),
                         Image.LANCZOS)
    out = io.BytesIO()
    img.save(out, format="JPEG", quality=quality, optimize=True)
    return out.getvalue(), "image/jpeg", img.size[0], img.size[1]
