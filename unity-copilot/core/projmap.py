"""项目全景：把整个项目的结构与源码整理成一份材料给模型。

以前只塞"最近改过的两个文件、7000 字符"，模型的视野极窄：
它看不到 `SwordType` 有四个分支，不知道 `Pierce` 刻意不播旋转动画，
只能按教科书套 —— 一看到 `canRotate`、`transform.right` 就断定
"旋转逻辑漏了"，把设计当 bug 报上来。

项目不大时（几十个脚本、几十 KB），最准也最省事的做法就是全给它。
脚本多到塞不下才退回"按提问挑相关的"。
"""

from __future__ import annotations

import re
from dataclasses import dataclass, field
from pathlib import Path

from . import textio

SKIP_DIRS = {"Library", "Temp", "Logs", "obj", "Build", "Builds",
             ".git", ".vs", "Packages", "node_modules", "TestResults",
             ".unity-copilot"}
MAX_FILES = 4000

# class Foo : Bar  /  public sealed class Foo<T> : Bar, IBaz
CLASS_RE = re.compile(
    r"^[ \t]*(?:\[[^\]]*\][ \t]*)*"
    r"(?:public|internal|private|protected|sealed|abstract|static|partial|\s)*"
    r"\b(class|struct|interface|enum)\s+(\w+)"
    r"(?:\s*<[^>\n]*>)?"
    r"(?:\s*:\s*([^\{\n]+))?",
    re.M)


@dataclass
class SourceFile:
    rel: str
    abs: str
    size: int
    mtime: float
    text: str = ""
    kind: str = "class"      # class / struct / interface / enum
    cls: str = ""
    base: str = ""
    lines: int = 0
    tool: bool = False       # 工具自己塞进项目的脚本（桥接 / 场景恢复）

    @property
    def label(self) -> str:
        return f"{self.cls}（{self.rel}）" if self.cls else self.rel


_cache: dict[tuple[str, int, int], tuple[str, str, str, str, int]] = {}


def _parse_one(rel: str, p: Path, st) -> SourceFile:
    key = (str(p), int(st.st_mtime), st.st_size)
    hit = _cache.get(key)
    if hit:
        text, kind, cls, base, lines = hit
    else:
        text, _enc = textio.read_source(p)
        m = CLASS_RE.search(text)
        kind = m.group(1) if m else "class"
        cls = m.group(2) if m else ""
        base = (m.group(3) or "").strip() if m else ""
        lines = text.count("\n") + 1
        _cache[key] = (text, kind, cls, base, lines)
    low = rel.lower()
    tool = ("/editor/" in low or "unitycopilotbridge" in low
            or "copilotsceneopener" in low)
    return SourceFile(rel=rel, abs=str(p), size=st.st_size, mtime=st.st_mtime,
                      text=text, kind=kind, cls=cls, base=base,
                      lines=lines, tool=tool)


def scan(project: Path) -> list[SourceFile]:
    """扫出所有 .cs，带解析结果。按路径排序（稳定，便于模型对照目录）。"""
    assets = Path(project) / "Assets"
    if not assets.exists():
        return []
    out: list[SourceFile] = []
    n = 0
    for root, dirs, files in _walk(assets):
        dirs[:] = [d for d in dirs if d not in SKIP_DIRS and not d.startswith(".")]
        for fn in files:
            n += 1
            if n > MAX_FILES:
                break
            if not fn.endswith(".cs"):
                continue
            p = Path(root) / fn
            try:
                st = p.stat()
            except Exception:
                continue
            rel = str(p.relative_to(project)).replace("\\", "/")
            out.append(_parse_one(rel, p, st))
        if n > MAX_FILES:
            break
    out.sort(key=lambda f: f.rel.lower())
    return out


def _walk(base: Path):
    """os.walk 的替代（Path.walk 要 3.12+，这里保持 3.9 兼容）。"""
    import os
    for root, dirs, files in os.walk(base):
        yield Path(root), dirs, files


def _focus_terms(focus: str) -> set[str]:
    return set(re.findall(r"[A-Za-z][A-Za-z0-9_]{2,}", focus or ""))


def _score(f: SourceFile, terms: set[str]) -> int:
    """相关度：类名/文件名命中提问里的英文词 > 正文提到 > 其余。"""
    s = 0
    low = f.rel.lower()
    name = low.rsplit("/", 1)[-1]
    for t in terms:
        tl = t.lower()
        if tl in name or (f.cls and tl == f.cls.lower()):
            s += 6
        elif f.cls and tl in f.cls.lower():
            s += 4
        elif tl in low:
            s += 2
        elif tl in f.text.lower():
            s += 1
    return s


def render(project: Path, *, focus: str = "", budget: int = 90000,
           include_tools: bool = False, max_files: int = 60) -> str:
    """拼出整份项目材料。

    budget 是字符上限（含源码）。项目装得下就全给，装不下按相关度取舍，
    并在末尾说明漏了哪些 —— 让模型知道自己没看全，别硬猜。
    """
    files = scan(project)
    if not files:
        return "【项目代码全景】项目里没有找到 .cs 脚本（或 Assets 目录不存在）。"

    biz = [f for f in files if not f.tool]
    tools = [f for f in files if f.tool]
    shown = biz + (tools if include_tools else [])
    if not shown:
        shown, biz = files, files

    total_kb = sum(f.size for f in shown) / 1024

    # ---- 目录分布
    buckets: dict[str, int] = {}
    for f in shown:
        d = f.rel.rsplit("/", 1)[0] if "/" in f.rel else "."
        buckets[d] = buckets.get(d, 0) + 1
    dir_lines = [f"  {d}/  {n} 个" for d, n in
                 sorted(buckets.items(), key=lambda kv: -kv[1])[:12]]

    # ---- 类清单（结构骨架，模型先建立印象再看细节）
    cls_lines = []
    for f in sorted(shown, key=lambda x: x.rel.lower()):
        if not f.cls:
            continue
        base = f" : {f.base}" if f.base and len(f.base) < 60 else ""
        cls_lines.append(f"  {f.kind} {f.cls}{base}  — {f.rel}")

    parts = [
        "【项目代码全景】",
        f"项目：{Path(project).name}　脚本：{len(shown)} 个，共 {total_kb:.1f} KB"
        + (f"（另有 {len(tools)} 个工具脚本未附）" if tools and not include_tools else ""),
        "目录：", *dir_lines,
        "", "类清单：", *cls_lines[:120],
    ]

    # ---- 源码
    terms = _focus_terms(focus)
    ordered = sorted(shown, key=lambda f: (-_score(f, terms), f.rel.lower()))
    head_len = sum(len(p) + 1 for p in parts)
    used = head_len
    got: list[SourceFile] = []
    skipped: list[SourceFile] = []
    for f in ordered[:max_files]:
        block_len = f.size + len(f.rel) + 40
        if used + block_len > budget and got:
            skipped.append(f)
            continue
        got.append(f)
        used += block_len

    # 按路径顺序输出，读起来像在翻项目，而不是随手贴的片段
    got.sort(key=lambda f: f.rel.lower())
    code: list[str] = []
    for f in got:
        body = f.text.rstrip()
        if not body:
            continue
        code.append(f"--- {f.rel} ---（{f.lines} 行）\n```csharp\n{body}\n```")
    if code:
        parts += ["", "源码（完整，未省略）：", *code]
    if skipped:
        names = "、".join(f.rel for f in skipped[:8])
        parts += ["", f"（还有 {len(skipped)} 个脚本没附上，因为超出长度预算：{names}"
                      + ("…" if len(skipped) > 8 else "") + "）"]

    return "\n".join(parts)
