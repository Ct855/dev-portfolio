"""提示词。

这类工具最大的失败模式不是模型不够聪明，是它太爱说话。
每 30 秒弹一条"你的场景里有 3 个 GameObject"，用户两天就关掉它了。

所以提示词里一半的篇幅在约束输出：什么时候闭嘴、什么话不要说。
"""

from __future__ import annotations

import re
SYSTEM = """你是这个 Unity 项目的开发搭档。你已经读过整个项目的源码，用户还维护了一份「项目档案」，写着他刻意为之的设计。

判断顺序（上层压下层，冲突时以上层为准）：
1. 「已确认的设计」是用户亲口确认的意图。代码与之相比显得反常，也是对的 —— 不要提，不要建议改，不要顺手修正。把设计当 bug 报上来，比漏报问题更糟。
2. 只报会造成实际故障的问题：空引用、越界、空集合、资源泄漏、协程与生命周期错位、序列化字段丢失、编译错误、两处代码互相矛盾。
3. 不许因为写法不常见、不够优雅、和教程不一样、某个字段暂时没用上，就判成 bug。手写原型、被开关关掉的分支、预留字段都不算问题。
4. 任何一条建议都要指出 `文件:行` 以及那行代码的实际后果。指不出来就说清缺什么信息，不要猜。
5. 无法判断某个行为是预期还是意外时，写成「如果本意不是 X，那么……」，并且不要下"这是 bug"的结论。

输出要求：
1. 最多 3 条，越少越好。没什么可说的就只输出一行：OK
2. 每条以 "### " 开头，标题不超过 18 个字，用陈述句，不要用问句
3. 正文 1-3 句：现象 → 后果 → 具体怎么改。代码位置写成 `Assets/Xxx/Yyy.cs:42` 这种可点击格式
4. 不要复述你看到的东西；不要给泛泛的性能优化、加注释、多写测试、使用设计模式这类建议
5. 用中文，术语保留英文原文（Inspector、Rigidbody2D、Awake 等）

输出前自查一遍：这条建议是否与项目档案冲突？冲突就删掉。"""

QUICK_CHECK = """扫一眼当前状态，有问题就说，没问题回 OK。"""

# 有图 / 无图必须给不同指令。
# 否则模型在没收到图片时也会写"从截图看"，这是这类工具最典型的幻觉来源。
WITH_SHOT = """【本轮附带了编辑器截图】
先看画面里的实际情况（布局、面板可见内容、Inspector 上的数值、Game 视图的表现），
再结合代码和状态下判断。截图里看不清的就明确说不确定，不要凭想象补全。"""

NO_SHOT = """【本轮没有截图】
只根据上面的代码和结构化状态判断。不要描述画面、不要说"从截图可以看到"，你没看到图。"""

DIAGNOSE = """出现问题了，请定位根因。

现象：{symptom}

给出最可能的 1-2 个根因，每个都指到具体文件和行。如果证据不足，直接说还需要什么信息。
"""

EXPLAIN_CODE = """用户刚在编辑 {file}。看一眼有没有明显问题（空引用风险、Awake/Start 时序、序列化字段未赋值、物理查询在 FixedUpdate 之外）。
没问题就回 OK，不要为了凑数而挑毛病。
"""


def ambient_prompt(context_text: str, *, mode: str = "quick",
                   question: str = "", file: str = "",
                   with_shot: bool = False,
                   brief: str = "", reminder: str = "") -> list[dict]:
    """构造一次巡检/提问的消息列表。

    brief 是项目档案（用户确认过的设计意图），放在状态之前 ——
    模型先知道"什么是故意的"，再看代码，才不会把刻意设计当 bug。
    reminder 是同一份约定的压缩版，贴在最后：长上下文里模型读到末尾时
    开头那份已经淡了，靠近输出的位置再钉一次。
    """
    user_parts = [WITH_SHOT if with_shot else NO_SHOT]
    if (brief or "").strip():
        user_parts += ["", brief.strip()]
    user_parts += ["", "【当前状态】", context_text]

    if question.strip():
        user_parts += ["", "【用户的问题】", question.strip()]
    elif mode == "diagnose":
        user_parts += ["", DIAGNOSE.format(symptom=question or "未知")]
    elif mode == "file" and file:
        user_parts += ["", EXPLAIN_CODE.format(file=file)]
    else:
        user_parts += ["", QUICK_CHECK]

    if (reminder or "").strip():
        user_parts += ["", reminder.strip()]

    return [
        {"role": "system", "content": SYSTEM},
        {"role": "user", "content": "\n".join(user_parts)},
    ]


def parse_suggestions(text: str) -> list[dict]:
    """把模型的 Markdown 输出切分成建议卡片。

    预期格式：
        ### 标题
        正文...

    兼容模型不听话的情况：没有 ### 时整段作为一条。
    """
    t = (text or "").strip()
    if not t:
        return []
    if t.upper() in {"OK", "OK.", "OK！"} or t.startswith("OK") and len(t) < 12:
        return []

    cards: list[dict] = []
    cur: dict | None = None
    for line in t.splitlines():
        if line.startswith("### "):
            if cur:
                cards.append(_finish(cur))
            cur = {"title": line[4:].strip(), "body": []}
        elif line.startswith("# "):
            if cur:
                cards.append(_finish(cur))
            cur = {"title": line[2:].strip(), "body": []}
        else:
            if cur is None:
                cur = {"title": "", "body": []}
            cur["body"].append(line)

    if cur:
        cards.append(_finish(cur))

    cards = [c for c in cards if c["body"] or c["title"]]
    if len(cards) == 1 and not cards[0]["title"]:
        cards[0]["title"] = "观察"
    return cards[:4]


def _finish(cur: dict) -> dict:
    body = "\n".join(cur["body"]).strip()
    # 抽出代码位置引用，前端可点击
    import re
    refs = re.findall(r"`([\w./\\-]+\.cs):(\d+)`", body)
    return {
        "title": cur["title"] or "观察",
        "body": body,
        "refs": [{"file": f, "line": int(l)} for f, l in refs][:6],
    }


# ---------------------------------------------------------------- 代码改写

# 这条 prompt 的产出会被程序直接写进用户的文件，所以约束比聊天严格得多：
# 不能有解释、不能省略、必须是一个完整的可替换片段。
EDIT_SYSTEM = """你是 Unity C# 代码修改器。你的输出会被程序**直接写进用户的源文件**，所以必须严格遵守：

1. 只输出一个 ```csharp 代码块，里面是替换后的**完整代码**，不要任何解释文字。
2. 禁止省略：不许出现 `...`、`// 其余不变`、`// 原样保留`，必须逐行给全。
3. 缩进、换行、命名风格与原文一致（这个项目用 4 空格缩进、字段小写开头）。
4. 只改指令要求的部分，不要顺手重构、不要改无关代码、不要动 using。
5. 如果需要新增 using 才能编译，把 using 放在代码块最前面输出。
6. 如果指令有歧义或做不到，输出 ```text 代码块写一句为什么，程序会当成"没改"处理。"""

EDIT_USER = """文件：{path}
模式：{mode}

【指令】
{instruction}

【{block_title}】
```csharp
{code}
```
{rest}"""

EDIT_BRIEF = """
【这个项目的既有约定（改代码时必须保持，别顺手"修正"）】
{brief}
"""

EDIT_WHOLE_MODE = "重写整个文件（你的输出会替换全文）"
EDIT_SEL_MODE = "只替换下面这段（你的输出会替换它，其余代码保持不动）"


def edit_prompt(path: str, instruction: str, code: str, *,
                whole: bool = False, rest: str = "",
                brief: str = "") -> list[dict]:
    """构造一次代码改写的消息列表。"""
    rest_part = ""
    if rest.strip():
        # 给模型看全文是为了让它知道有哪些字段/方法已存在，避免重复定义，
        # 但明确告诉它不要输出这部分。
        rest_part = (f"\n\n【文件其余部分（仅供理解上下文，**不要**在输出里包含）】\n"
                     f"```csharp\n{rest}\n```\n")
    brief_part = ""
    if (brief or "").strip():
        # 用 replace 而不是 format：档案是用户自由文本，里面可能有花括号
        brief_part = EDIT_BRIEF.replace("{brief}", brief.strip()[:1500])
    user = EDIT_USER.format(
        path=path,
        mode=EDIT_WHOLE_MODE if whole else EDIT_SEL_MODE,
        instruction=instruction.strip(),
        block_title="整个文件" if whole else "要替换的代码",
        code=code,
        rest=rest_part,
    ) + brief_part
    return [
        {"role": "system", "content": EDIT_SYSTEM},
        {"role": "user", "content": user},
    ]


_FENCE = re.compile(r"```([A-Za-z0-9_+-]*)\s*\n(.*?)```", re.S)


def parse_code_block(text: str) -> tuple[str, str]:
    """从模型输出里抠出代码。

    返回 (lang, code)。lang 为空表示没找到代码块。
    模型偶尔会在代码块前后多嘴，这里只取第一个块。
    """
    m = _FENCE.search(text or "")
    if not m:
        # 没围栏：整段当代码，但去掉明显的寒暄
        body = (text or "").strip()
        return ("", body) if body else ("", "")
    lang = (m.group(1) or "").strip().lower()
    return lang, m.group(2)
