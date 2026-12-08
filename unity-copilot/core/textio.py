"""按原编码读写源码。

中文 Windows 上的 Unity 项目里，.cs 大量是 GBK —— 直接用 UTF-8 读会整片变成
乱码（实测 `ThrowSwordSkill.cs` 里 `[Header("穿透信息")]` 全成了问号）。
读错只是难看，写回去时转码会把用户整个文件炸成一片 diff。

读、写都走这里，两边保持同一条判断。
"""

from __future__ import annotations

import codecs
from pathlib import Path

ENCODINGS = ("utf-8", "utf-8-sig", "gb18030", "big5")
MAX_SOURCE_BYTES = 2 * 1024 * 1024


def decode_text(raw: bytes) -> tuple[str, str]:
    """返回 (文本, 编码)。"""
    if raw.startswith(codecs.BOM_UTF8):
        return raw.decode("utf-8-sig"), "utf-8-sig"
    try:
        return raw.decode("utf-8"), "utf-8"
    except UnicodeDecodeError:
        pass
    # GB18030 是 GBK/GB2312 的超集，放前面；big5 兜底繁体项目
    for enc in ("gb18030", "big5"):
        try:
            return raw.decode(enc), enc
        except UnicodeDecodeError:
            continue
    return raw.decode("utf-8", "replace"), "utf-8"


def read_source(path: str | Path,
                max_bytes: int = MAX_SOURCE_BYTES) -> tuple[str, str]:
    """读源码，返回 (文本, 编码)。读不到就给空串，不抛异常。"""
    p = Path(path)
    try:
        raw = p.read_bytes()
    except Exception:
        return "", "utf-8"
    if len(raw) > max_bytes:
        text, enc = decode_text(raw[:max_bytes])
        return text + "\n... 文件过大，后面已截断 ...", enc
    return decode_text(raw)


def write_source(path: str | Path, text: str, encoding: str = "utf-8") -> str:
    """按指定编码写回，返回实际用的编码。

    原文件是 GBK 但新内容里有 GBK 表达不了的字符（生僻字/emoji）时，
    只能升到 UTF-8 —— 否则保存直接失败，比转码更糟。
    """
    enc = encoding if encoding in ENCODINGS else "utf-8"
    try:
        data = text.encode(enc)
    except UnicodeEncodeError:
        enc = "utf-8"
        data = text.encode("utf-8")
    p = Path(path)
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_bytes(data)
    return enc
