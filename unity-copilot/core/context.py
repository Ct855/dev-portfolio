"""上下文收集。

这是"建议有没有价值"的分水岭。模型只看到一张编辑器截图时，
只能说出"这是一个 Unity 界面，建议你优化性能"这种废话。
把「刚改了哪个脚本、编译器报了什么、场景里选中了什么、控制台最后几条错误」
一起给它，它才能说出"你第 42 行的 target 在 Awake 里还没赋值"。
"""

from __future__ import annotations

import os
import re
import time
from dataclasses import dataclass, field
from pathlib import Path

from . import projmap, unity

SKIP_DIRS = {"Library", "Temp", "Logs", "obj", "Build", "Builds",
             ".git", ".vs", "Packages", "node_modules", "TestResults"}
MAX_SCAN_FILES = 20000

# 中文提问 → 英文脚本名关键词。是小词表不是模型：
# 用户问"玩家移动"，最相关的是 player.cs / PlayerController.cs，
# 但按修改时间排它可能排到第五位，于是上下文里塞的是别的脚本，
# 模型只能说"我看不到移动相关代码"。
ZH_HINTS: dict[str, tuple[str, ...]] = {
    "玩家": ("player",), "角色": ("player", "entity", "character"),
    "移动": ("move", "playermove", "controller"), "跳跃": ("jump",),
    "敌人": ("enemy",), "怪物": ("enemy",), "技能": ("skill",),
    "攻击": ("attack",), "伤害": ("damage", "health"), "生命": ("health", "hp"),
    "血": ("health", "hp"), "动画": ("anim",), "相机": ("camera",),
    "镜头": ("camera",), "道具": ("item",), "背包": ("inventory",),
    "存档": ("save",), "音效": ("audio", "sound"), "输入": ("input",),
    "状态": ("state",), "关卡": ("level",), "界面": ("ui", "menu"),
}


def _focus_terms(focus: str) -> set[str]:
    """从用户提问里抽可能出现在脚本名中的英文线索。"""
    terms = set(re.findall(r"[a-z][a-z0-9_]{2,}", (focus or "").lower()))
    for zh, ens in ZH_HINTS.items():
        if zh in (focus or ""):
            terms.update(ens)
    return terms


@dataclass
class ScriptFile:
    path: str          # 相对项目根
    abs_path: str
    mtime: float
    size: int

    @property
    def age_s(self) -> float:
        return time.time() - self.mtime


def scan_scripts(project: Path, limit_minutes: float = 90) -> list[ScriptFile]:
    """扫描 Assets 下最近改动过的 C# 文件，新的在前。"""
    assets = project / "Assets"
    if not assets.exists():
        return []
    cutoff = time.time() - limit_minutes * 60
    found: list[ScriptFile] = []
    n = 0
    for root, dirs, files in os.walk(assets):
        dirs[:] = [d for d in dirs if d not in SKIP_DIRS and not d.startswith(".")]
        for fn in files:
            n += 1
            if n > MAX_SCAN_FILES:
                break
            if not fn.endswith(".cs"):
                continue
            ap = Path(root) / fn
            try:
                st = ap.stat()
            except Exception:
                continue
            if st.st_mtime < cutoff:
                continue
            found.append(ScriptFile(str(ap.relative_to(project)).replace("\\", "/"),
                                    str(ap), st.st_mtime, st.st_size))
        if n > MAX_SCAN_FILES:
            break
    found.sort(key=lambda x: x.mtime, reverse=True)
    return found


def read_snippet(path: str, max_lines: int = 160, max_chars: int = 6000) -> str:
    """读脚本内容。超长时保留头尾 —— 类的声明和最近改动通常在两端。"""
    try:
        text = Path(path).read_text(encoding="utf-8", errors="replace")
    except Exception:
        return ""
    lines = text.splitlines()
    if len(lines) > max_lines:
        head = lines[: int(max_lines * 0.7)]
        tail = lines[-int(max_lines * 0.3):]
        lines = head + [f"... 省略 {len(lines) - max_lines} 行 ..."] + tail
    s = "\n".join(lines)
    if len(s) > max_chars:
        half = max_chars // 2
        s = s[:half] + "\n... 内容过长已截断 ...\n" + s[-half:]
    return s


def _fmt_age(sec: float) -> str:
    if sec < 60:
        return f"{int(sec)} 秒前"
    if sec < 3600:
        return f"{int(sec / 60)} 分钟前"
    return f"{sec / 3600:.1f} 小时前"


@dataclass
class ProjectContext:
    project: Path
    scripts: list[ScriptFile] = field(default_factory=list)
    errors: list[dict] = field(default_factory=list)
    bridge: dict | None = None
    log_errors: list[str] = field(default_factory=list)

    # ---- 给模型看的文本

    def to_prompt(self, include_code: bool = True,
                  budget_chars: int = 90000,
                  focus: str = "") -> str:
        parts: list[str] = []
        parts.append(f"项目：{self.project.name}（{self.project}）")

        b = self.bridge
        if b:
            scene = b.get("scene") or {}
            parts.append(
                f"编辑器状态：{'Play 运行中' if b.get('isPlaying') else '编辑模式'}"
                f"{'（已暂停）' if b.get('isPaused') else ''}"
                f"{'，正在编译' if b.get('isCompiling') else ''}")
            if scene.get("name"):
                parts.append(f"当前场景：{scene.get('name')}"
                             + (f"  {scene.get('path')}" if scene.get("path") else ""))
            sel = b.get("selection") or []
            if sel:
                lines = []
                for s in sel[:4]:
                    comps = ", ".join(s.get("components") or []) or "无组件"
                    lines.append(f"  - {s.get('path')}  [{comps}]")
                parts.append("当前选中：\n" + "\n".join(lines))
            play_s = b.get("playSeconds")
            if b.get("isPlaying") and isinstance(play_s, (int, float)):
                parts.append(f"已运行：{play_s:.1f} 秒")
        else:
            parts.append("编辑器状态：未知（未安装桥接脚本，"
                         "拿不到场景/选中对象/是否在 Play）")

        if self.errors:
            lines = [f"  {e['file']}({e['line']}): {e['code']} {e['message']}"
                     for e in self.errors[:6]]
            parts.append("编译错误/警告：\n" + "\n".join(lines))

        cons = (b or {}).get("console") or []
        if cons:
            lines = []
            for c in cons[:10]:
                lvl = c.get("level", "log")
                msg = (c.get("message") or "").strip().replace("\n", " ")[:200]
                loc = c.get("frame") or ""
                lines.append(f"  [{lvl}] {msg}" + (f"   @{loc}" if loc else ""))
            parts.append("控制台最近记录：\n" + "\n".join(lines))
        elif self.log_errors:
            parts.append("编辑器日志错误：\n" + "\n".join(
                "  " + x for x in self.log_errors[:6]))

        if self.scripts:
            lines = [f"  {s.path}（{_fmt_age(s.age_s)}，{s.size} 字节）"
                     for s in self.scripts[:8]]
            parts.append("最近改动过的脚本：\n" + "\n".join(lines))

        text = "\n\n".join(parts)

        if include_code and budget_chars > 0:
            # 整份项目材料。项目小的时候全给（实测这个 RPG 只有 37KB / 16 个脚本），
            # 模型能看到 SwordType 的四个分支和 SetUpSword 里的 pierce 判断，
            # 不会再把"穿刺剑不旋转"当成漏掉的旋转。
            text += "\n\n" + projmap.render(self.project, focus=focus,
                                           budget=budget_chars)

        return text

    def summary(self) -> dict:
        b = self.bridge or {}
        return {
            "project": self.project.name,
            "is_playing": bool(b.get("isPlaying")),
            "is_paused": bool(b.get("isPaused")),
            "is_compiling": bool(b.get("isCompiling")),
            "scene": (b.get("scene") or {}).get("name"),
            "selection": [s.get("path") for s in (b.get("selection") or [])][:6],
            "compile_issues": len(self.errors),
            "console_recent": len(b.get("console") or []),
            "recent_scripts": [s.path for s in self.scripts[:6]],
            "has_bridge": bool(self.bridge),
        }


def build(project: Path, *, include_code: bool = True) -> ProjectContext:
    ctx = ProjectContext(project=project)
    # 窗口给到 60 天：之前只扫 90 分钟内改过的文件，用户隔一天再打开工具，
    # 上下文里就只剩工具自己写的桥接脚本，等于没有代码可看。
    # 候选多了以后由 to_prompt 里的排序（排除 Editor / 命中提问关键词 / 新旧）决定谁入选。
    ctx.scripts = scan_scripts(project, limit_minutes=60 * 24 * 60)
    ctx.errors = unity.compile_errors(project)
    ctx.bridge = unity.read_bridge_state(project)
    return ctx
