"""项目档案：用户亲口确认的设计意图。

这是"AI 到底懂不懂这个项目"的分水岭。模型看代码只能猜意图：
`SetUpSword` 里只有 `amountofpierce <= 0` 才开旋转动画，它不会知道
"穿刺剑本来就不该转"，于是把刻意设计当成 bug 报上来，还建议你"补上旋转"。

档案存在项目根的 `.unity-copilot/brief.md`（跟项目走，可以直接用记事本改）：

    # 项目说明
    这是什么游戏、整体架构约定

    # 已确认的设计（不是 bug）
    - 2026-11-08 19:25 | 穿刺剑扔出后保持朝向、不旋转，刻意设计

每次分析都把「已确认的设计」放在提示词最前面，并明确告诉模型：
这里写的东西优先级高于它的代码直觉，不许当 bug 提。
"""

from __future__ import annotations

import time
from dataclasses import dataclass, field
from pathlib import Path

DIR_NAME = ".unity-copilot"
FILE_NAME = "brief.md"

INTRO_HEAD = "项目说明"
RULE_HEAD = "已确认的设计"

TEMPLATE = f"""# {INTRO_HEAD}

（用几句话说清这个项目是什么、你希望 AI 遵守什么约定。
例如：2D 横版动作游戏，玩家用四种剑技能战斗；我写的都是原型代码，
优先保证手感，不要建议我引入框架或重构。）

# {RULE_HEAD}

（这里记的是"我故意这么写的"，AI 不允许把它当成 bug。
每次点建议卡片上的「这是设计」也会自动往这里加一条。）
"""


@dataclass
class Brief:
    intro: str = ""
    rules: list[dict] = field(default_factory=list)   # [{"ts": str, "text": str}]
    path: str = ""

    @property
    def empty(self) -> bool:
        return not self.intro.strip() and not self.rules


def brief_path(project: Path) -> Path:
    return Path(project) / DIR_NAME / FILE_NAME


def _parse(text: str) -> Brief:
    intro_lines: list[str] = []
    rules: list[dict] = []
    section = ""
    for line in text.splitlines():
        s = line.strip()
        if s.startswith("# "):
            section = s[2:].strip()
            continue
        if section.startswith(RULE_HEAD):
            if s.startswith(("- ", "* ")):
                body = s[2:].strip()
                ts = ""
                if "|" in body:
                    head, _, rest = body.partition("|")
                    if head.strip()[:4].isdigit():
                        ts, body = head.strip(), rest.strip()
                if body:
                    rules.append({"ts": ts, "text": body})
        elif section.startswith(INTRO_HEAD):
            intro_lines.append(line)
    intro = "\n".join(intro_lines).strip()
    # 模板里的提示语不算内容
    if intro.startswith("（") and intro.endswith("）"):
        intro = ""
    intro = "\n".join(l for l in intro.splitlines() if not l.strip().startswith("（"))
    return Brief(intro=intro.strip(), rules=rules)


def load(project: Path) -> Brief:
    p = brief_path(project)
    b = Brief(path=str(p))
    if not p.exists():
        return b
    try:
        from . import textio
        text, _ = textio.read_source(p)
    except Exception:
        return b
    parsed = _parse(text)
    b.intro = parsed.intro
    b.rules = parsed.rules
    return b


def render(intro: str, rules: list[dict]) -> str:
    out = [f"# {INTRO_HEAD}", "", (intro or "").strip(), "",
           f"# {RULE_HEAD}", ""]
    for r in rules:
        ts = (r.get("ts") or "").strip()
        txt = (r.get("text") or "").strip()
        if not txt:
            continue
        out.append(f"- {ts + ' | ' if ts else ''}{txt}")
    return "\n".join(out).rstrip() + "\n"


def save(project: Path, intro: str, rules: list[dict]) -> Brief:
    p = brief_path(project)
    p.parent.mkdir(parents=True, exist_ok=True)
    clean = [{"ts": str(r.get("ts") or "").strip(),
              "text": str(r.get("text") or "").strip()[:400]}
             for r in rules if str(r.get("text") or "").strip()]
    p.write_text(render(intro, clean), encoding="utf-8")
    return Brief(intro=(intro or "").strip(), rules=clean, path=str(p))


def ensure(project: Path) -> Brief:
    """没有档案就落一份模板，让用户知道有地方可以写。"""
    p = brief_path(project)
    if not p.exists():
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(TEMPLATE, encoding="utf-8")
        return Brief(path=str(p))
    return load(project)


def add_rule(project: Path, text: str, *, ts: str | None = None) -> Brief:
    text = (text or "").strip()
    if not text:
        return load(project)
    b = load(project)
    key = text.replace(" ", "")
    for r in b.rules:          # 同一条别记两遍
        if r["text"].replace(" ", "") == key:
            return b
    b.rules.append({"ts": ts or time.strftime("%Y-%m-%d %H:%M"), "text": text[:400]})
    return save(project, b.intro, b.rules)


def delete_rule(project: Path, index: int) -> Brief:
    b = load(project)
    if 0 <= index < len(b.rules):
        b.rules.pop(index)
        return save(project, b.intro, b.rules)
    return b


def prompt_block(project: Path, max_chars: int = 6000) -> str:
    """给模型看的档案块。没有内容就返回空串。"""
    b = load(project)
    if b.empty:
        return ""

    parts: list[str] = []
    if b.intro.strip():
        parts.append(b.intro.strip()[:3000])
    if b.rules:
        lines = [f"  - {r['text']}" for r in b.rules[:40]]
        parts.append("【已确认的设计 —— 以下行为是用户故意的，"
                     "不许当成 bug、不许建议改掉、不许顺手修正】\n"
                     + "\n".join(lines))

    body = "\n\n".join(parts).strip()
    if len(body) > max_chars:
        body = body[:max_chars] + "\n…（档案过长已截断）"
    return ("【项目档案（用户亲口写下的意图，优先级高于你对代码的任何判断）】\n"
            + body)


def reminder(project: Path, max_chars: int = 1200) -> str:
    """放在提问之后、模型开始输出之前的一段重申。

    只在开头声明不够：上下文里塞了 1600 行代码以后，模型读到文件末尾时
    已经把开头那份档案忘得差不多了。实测同一个设计（穿刺剑不旋转）
    开头写了，它结尾还是能给你产出一张"穿刺剑命中后仍会触发旋转动画"的卡片。
    所以把约定再压缩一遍，贴到最靠近输出的位置。
    """
    b = load(project)
    if not b.rules:
        return ""
    lines = []
    for r in b.rules[:12]:
        text = r["text"].strip().replace("\n", " ")
        lines.append("  · " + (text[:90] + "…" if len(text) > 90 else text))
    body = ("【写建议前最后确认一遍】项目档案里这些行为是用户故意做的：\n"
            + "\n".join(lines)
            + "\n凡涉及上面这些行为：不要报 bug、不要建议改、不要在标题里下"
              "「该有某行为却没有」这种判断。如果你不确定某段代码的含义，"
              "就不要为它写一条建议。")
    if len(body) > max_chars:
        body = body[:max_chars] + "\n…"
    return body
