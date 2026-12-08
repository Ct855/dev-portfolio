# -*- coding: utf-8 -*-
"""Render the fusion chart from CARD_REFERENCE.md data into a PNG poster."""
from pathlib import Path
import html
import subprocess
from PIL import Image

DOCS_DIR = Path(__file__).resolve().parents[1] / "docs"
HTML_PATH = DOCS_DIR / "fusion_chart.html"
PNG_PATH = DOCS_DIR / "fusion_chart.png"
CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"

MATERIAL_COLORS = {
    "木": "#6f9e5a",
    "石": "#8f98a3",
    "热油": "#d99a3d",
    "火药": "#d4634f",
    "皮革": "#b07b4f",
    "麻绳": "#c2a36b",
    "铁片": "#8096aa",
    "毒药": "#9b7fc7",
    "雷石": "#5faec9",
    "基础打击": "#d9694f",
    "基础防御": "#6fa8c9",
    "剑劈砍": "#d9694f",
    "格挡": "#6fa8c9",
    "淬毒刃": "#8f6bb0",
    "雷矛": "#5faec9",
    "引燃": "#d99a3d",
    "拆解": "#8096aa",
    "烟雾弹": "#9aa0a6",
    "荆棘甲": "#b07b4f",
    "连击": "#d9694f",
    "处决": "#d9694f",
    "破甲刺": "#d9694f",
    "坚守": "#8f98a3",
    "蓄势斩": "#d9694f",
}

SHORT = {
    "基础打击": "打",
    "基础防御": "防",
    "木": "木",
    "石": "石",
    "热油": "油",
    "火药": "火",
    "皮革": "皮",
    "麻绳": "绳",
    "铁片": "铁",
    "毒药": "毒",
    "雷石": "雷",
    "剑劈砍": "剑",
    "格挡": "格",
    "淬毒刃": "淬",
    "雷矛": "矛",
    "引燃": "引",
    "拆解": "拆",
    "烟雾弹": "烟",
    "荆棘甲": "荆",
    "连击": "连",
    "处决": "处",
    "破甲刺": "破",
    "坚守": "守",
    "蓄势斩": "蓄",
}

TYPE_COLORS = {
    "attack": "#d9694f",
    "defense": "#6fa8c9",
    "skill": "#7fc7b3",
}
TYPE_LABELS = {
    "attack": "攻击",
    "defense": "防御",
    "skill": "技巧",
}

POSITIONS = {
    "duo": [(0, 1), (1, 1)],
    "line_end": [(0, 1), (1, 1), (2, 1)],
    "line_center": [(0, 1), (1, 1), (2, 1)],
    "line": [(0, 1), (1, 1), (2, 1)],
    "L": [(0, 0), (0, 1), (1, 1)],
    "2x2": [(0, 0), (0, 1), (1, 0), (1, 1)],
    "cross": [(1, 1), (0, 1), (1, 0), (1, 2), (2, 1)],
    "x": [(1, 1), (0, 0), (0, 2), (2, 0), (2, 2)],
}

SECTIONS = [
    {
        "title": "第一章 · 二连与三连",
        "desc": "起手基础牌就能做的第一批组合；三连看基底位置。",
        "recipes": [
            {"p": "duo", "cells": ["基础打击", "热油"], "bi": 0, "name": "烈焰打击", "type": "attack", "effect": "10 伤；带油则点燃（15 伤 + 燃 7），否则挂油。"},
            {"p": "duo", "cells": ["基础打击", "火药"], "bi": 0, "name": "爆裂斩", "type": "attack", "effect": "12 伤 + 溅射 4；燃属性，可触发点燃。"},
            {"p": "duo", "cells": ["基础打击", "基础防御"], "bi": 0, "name": "剑盾一体", "type": "attack", "effect": "6 伤 + 3 挡 + 破甲 1。"},
            {"p": "duo", "cells": ["基础打击", "麻绳"], "bi": 0, "name": "缚身刺", "type": "attack", "effect": "8 伤 + 虚弱 1。"},
            {"p": "duo", "cells": ["木", "铁片"], "bi": 0, "name": "铁木棒", "type": "attack", "effect": "10 伤 + 破甲 1。"},
            {"p": "duo", "cells": ["皮革", "石"], "bi": 0, "name": "石革甲", "type": "defense", "effect": "10 挡 + 稳固（合计 12 挡）。"},
            {"p": "duo", "cells": ["皮革", "热油"], "bi": 0, "name": "烟幕甲", "type": "defense", "effect": "9 挡 + 虚弱 1。"},
            {"p": "duo", "cells": ["基础防御", "石"], "bi": 0, "name": "石壁撞击", "type": "defense", "effect": "9 挡 + 5 伤。"},
            {"p": "duo", "cells": ["基础防御", "火药"], "bi": 0, "name": "爆烟", "type": "defense", "effect": "10 挡 + 虚弱 1。"},
            {"p": "line_end", "cells": ["基础打击", "热油", "木"], "bi": 0, "name": "烈焰长枪", "type": "attack", "effect": "16 伤 + 贯穿；带油则点燃（24 伤 + 燃 12），否则挂油。"},
            {"p": "duo", "cells": ["皮革", "皮革"], "bi": 0, "name": "包裹", "type": "skill", "effect": "0 费；回合结束保留 1 张手牌。"},
            {"p": "line", "cells": ["皮革", "皮革", "皮革"], "bi": 0, "name": "背包", "type": "skill", "effect": "0 费；消耗；本局回合结束手牌不再弃置。"},
            {"p": "line_center", "cells": ["热油", "基础打击", "木"], "bi": 1, "name": "烈焰横扫", "type": "attack", "effect": "14 伤 + 溅射 4；带油则点燃（21 伤 + 燃 10），否则挂油。"},
            {"p": "line_end", "cells": ["基础打击", "毒药", "毒药"], "bi": 0, "name": "毒矛", "type": "attack", "effect": "10 伤 + 贯穿；按毒药规则施加毒 10。"},
            {"p": "line_center", "cells": ["毒药", "基础打击", "毒药"], "bi": 1, "name": "毒雾", "type": "attack", "effect": "8 伤 + 溅射 4；按毒药规则施加毒 8。"},
        ],
    },
    {
        "title": "第一章 · L 形",
        "desc": "三张牌的中阶出口，偏机关、抽牌和减益。",
        "recipes": [
            {"p": "L", "cells": ["火药", "麻绳", "铁片"], "bi": 0, "name": "爆索", "type": "attack", "effect": "10 伤 + 溅射 4 + 虚弱 1。"},
            {"p": "L", "cells": ["木", "皮革", "麻绳"], "bi": 0, "name": "长弓", "type": "attack", "effect": "10 伤 + 抽 1 + 贯穿。"},
            {"p": "L", "cells": ["石", "铁片", "热油"], "bi": 0, "name": "熔火盾", "type": "defense", "effect": "14 挡 + 破甲 3。"},
            {"p": "L", "cells": ["毒药", "热油", "火药"], "bi": 0, "name": "毒烟弹", "type": "attack", "effect": "8 伤；施毒 8；油 / 燃按 2.1 结算。"},
            {"p": "L", "cells": ["皮革", "热油", "麻绳"], "bi": 0, "name": "烟幕披风", "type": "defense", "effect": "12 挡 + 虚弱 1。"},
        ],
    },
    {
        "title": "第一章 · 2×2 同料",
        "desc": "四张同料走专精，低卡第一次变成终端。",
        "recipes": [
            {"p": "2x2", "cells": ["木"] * 4, "bi": 0, "name": "古木战车", "type": "attack", "effect": "18 伤 + 8 挡。"},
            {"p": "2x2", "cells": ["石"] * 4, "bi": 0, "name": "石傀儡甲", "type": "defense", "effect": "24 挡 + 稳固（合计 26 挡）。"},
            {"p": "2x2", "cells": ["火药"] * 4, "bi": 0, "name": "炸药桶", "type": "attack", "effect": "16 伤 + 溅射 8；燃属性。"},
            {"p": "2x2", "cells": ["皮革"] * 4, "bi": 0, "name": "游侠披风", "type": "defense", "effect": "18 挡 + 抽 2。"},
            {"p": "2x2", "cells": ["热油"] * 4, "bi": 0, "name": "火油池", "type": "attack", "effect": "12 伤；带油则点燃（18 伤 + 燃 9），否则挂油。"},
            {"p": "2x2", "cells": ["麻绳"] * 4, "bi": 0, "name": "缚网", "type": "attack", "effect": "8 伤 + 虚弱 3 + 抽 1。"},
            {"p": "2x2", "cells": ["铁片"] * 4, "bi": 0, "name": "铁刺甲", "type": "defense", "effect": "16 挡 + 反击 4。"},
            {"p": "2x2", "cells": ["毒药"] * 4, "bi": 0, "name": "万毒池", "type": "attack", "effect": "8 伤；按毒药规则施加毒 8。"},
        ],
    },
    {
        "title": "第一章 · 2×2 双料",
        "desc": "2+2 走复合，用两种低卡拼出高阶功能。",
        "recipes": [
            {"p": "2x2", "cells": ["木", "木", "石", "石"], "bi": 0, "name": "攻城槌", "type": "attack", "effect": "20 伤 + 破甲 3。"},
            {"p": "2x2", "cells": ["火药", "火药", "铁片", "铁片"], "bi": 0, "name": "爆裂重锤", "type": "attack", "effect": "18 伤 + 溅射 6；燃属性。"},
            {"p": "2x2", "cells": ["热油", "热油", "火药", "火药"], "bi": 0, "name": "烈焰风暴", "type": "attack", "effect": "14 伤 + 溅射 4；带油则点燃（21 伤 + 燃 10），否则挂油。"},
            {"p": "2x2", "cells": ["麻绳", "麻绳", "铁片", "铁片"], "bi": 0, "name": "铁网绞杀", "type": "attack", "effect": "12 伤 + 虚弱 2 + 破甲 3。"},
            {"p": "2x2", "cells": ["木", "木", "皮革", "皮革"], "bi": 0, "name": "猎手护甲", "type": "defense", "effect": "16 挡 + 抽 1。"},
            {"p": "2x2", "cells": ["石", "石", "皮革", "皮革"], "bi": 0, "name": "重装壁垒", "type": "defense", "effect": "22 挡 + 稳固。"},
            {"p": "2x2", "cells": ["毒药", "毒药", "火药", "火药"], "bi": 0, "name": "毒爆弹", "type": "attack", "effect": "10 伤 + 溅射 4；施毒 10；燃属性。"},
        ],
    },
    {
        "title": "扩展 · 二连",
        "desc": "用新招式、毒、雷和状态联动做二连。",
        "recipes": [
            {"p": "duo", "cells": ["淬毒刃", "毒药"], "bi": 0, "name": "剧毒之刃", "type": "attack", "effect": "10 伤；目标每层中毒 +2 伤。"},
            {"p": "duo", "cells": ["雷矛", "雷石"], "bi": 0, "name": "雷霆一击", "type": "attack", "effect": "12 伤 + 易伤 2。"},
            {"p": "duo", "cells": ["引燃", "热油"], "bi": 0, "name": "火油弹", "type": "attack", "effect": "8 伤；油 / 燃按 2.1 结算。"},
            {"p": "duo", "cells": ["拆解", "铁片"], "bi": 0, "name": "破甲重击", "type": "attack", "effect": "8 伤；移除目标全部格挡。"},
            {"p": "duo", "cells": ["烟雾弹", "麻绳"], "bi": 0, "name": "烟缚", "type": "defense", "effect": "8 挡 + 虚弱 2。"},
            {"p": "duo", "cells": ["荆棘甲", "皮革"], "bi": 0, "name": "荆棘皮甲", "type": "defense", "effect": "12 挡 + 反击 4。"},
            {"p": "duo", "cells": ["连击", "热油"], "bi": 0, "name": "火焰连击", "type": "attack", "effect": "4 伤 ×2；每段油 / 燃按 2.1 结算。"},
            {"p": "duo", "cells": ["处决", "破甲刺"], "bi": 0, "name": "处决刺", "type": "attack", "effect": "12 伤；目标 <30% 则 24。"},
            {"p": "duo", "cells": ["坚守", "石"], "bi": 0, "name": "石壁", "type": "defense", "effect": "14 挡 + 保留 5。"},
            {"p": "duo", "cells": ["蓄势斩", "火药"], "bi": 0, "name": "蓄爆斩", "type": "attack", "effect": "12 伤；下回合第一击 +4。"},
        ],
    },
    {
        "title": "扩展 · 十字",
        "desc": "五卡终极，中心是基底；每场限 1 次。",
        "recipes": [
            {"p": "cross", "cells": ["剑劈砍", "火药", "火药", "火药", "火药"], "bi": 0, "name": "炉心爆裂", "type": "attack", "effect": "30 伤 + 溅射 10；燃属性。"},
            {"p": "cross", "cells": ["格挡", "皮革", "皮革", "皮革", "皮革"], "bi": 0, "name": "移动堡垒", "type": "defense", "effect": "32 挡 + 稳固。"},
            {"p": "cross", "cells": ["热油", "木", "木", "木", "木"], "bi": 0, "name": "火葬柴堆", "type": "attack", "effect": "24 伤；油 / 燃按 2.1 结算。"},
            {"p": "cross", "cells": ["麻绳", "铁片", "铁片", "铁片", "铁片"], "bi": 0, "name": "铁网天罗", "type": "attack", "effect": "20 伤 + 虚弱 3 + 破甲 6。"},
            {"p": "cross", "cells": ["毒药", "毒药", "毒药", "毒药", "毒药"], "bi": 0, "name": "万毒核心", "type": "attack", "effect": "18 伤；按毒药规则施加毒 18。"},
            {"p": "cross", "cells": ["雷石", "雷石", "雷石", "雷石", "雷石"], "bi": 0, "name": "雷神之锤", "type": "attack", "effect": "24 伤 + 易伤 4。"},
        ],
    },
    {
        "title": "扩展 · 斜十字",
        "desc": "同样五卡，中心 + 四角，走功能终极。",
        "recipes": [
            {"p": "x", "cells": ["热油", "木", "木", "石", "铁片"], "bi": 0, "name": "四象炉", "type": "skill", "effect": "16 伤 + 16 挡 + 抽 2。"},
            {"p": "x", "cells": ["麻绳", "皮革", "皮革", "铁片", "铁片"], "bi": 0, "name": "天罗地网", "type": "attack", "effect": "12 伤 + 虚弱 3 + 破甲 3 + 抽 1。"},
            {"p": "x", "cells": ["毒药", "毒药", "毒药", "雷石", "雷石"], "bi": 0, "name": "毒雷星阵", "type": "attack", "effect": "10 伤；施毒 10 + 易伤 2。"},
        ],
    },
    {
        "title": "扩展 · 方向性直线",
        "desc": "同一组牌，基底在端点和中心，产物不同。",
        "recipes": [
            {"p": "line_end", "cells": ["铁片", "雷石", "雷石"], "bi": 0, "name": "雷枪", "type": "attack", "effect": "12 伤 + 易伤 2 + 贯穿。"},
            {"p": "line_center", "cells": ["雷石", "铁片", "雷石"], "bi": 1, "name": "雷暴", "type": "attack", "effect": "10 伤 + 易伤 2 + 溅射 4。"},
        ],
    },
]


def rgba(hex_color, alpha):
    h = hex_color.lstrip("#")
    r, g, b = int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)
    return f"rgba({r},{g},{b},{alpha})"


def chips(cells, base_name):
    order = []
    counts = {}
    for cell in cells:
        if cell not in counts:
            order.append(cell)
            counts[cell] = 0
        counts[cell] += 1
    out = []
    for name in order:
        color = MATERIAL_COLORS.get(name, "#b9a07a")
        cls = "chip base" if name == base_name else "chip"
        suffix = f" ×{counts[name]}" if counts[name] > 1 else ""
        base_tag = " · 基" if name == base_name else ""
        out.append(
            f'<span class="{cls}"><i style="background:{color}"></i>'
            f"{html.escape(name)}{suffix}{base_tag}</span>"
        )
    return "".join(out)


def pattern_html(pattern, cells, base_index):
    positions = POSITIONS[pattern]
    coord_to_cell = {}
    for idx, coord in enumerate(positions):
        coord_to_cell[coord] = idx
    parts = []
    for y in range(3):
        for x in range(3):
            coord = (x, y)
            if coord not in coord_to_cell:
                parts.append('<div class="cell empty"></div>')
                continue
            idx = coord_to_cell[coord]
            name = cells[idx]
            color = MATERIAL_COLORS.get(name, "#b9a07a")
            label = SHORT.get(name, name[:1])
            cls = "cell filled base" if idx == base_index else "cell filled"
            parts.append(
                f'<div class="{cls}" style="background:{color}">'
                f'<span>{html.escape(label)}</span></div>'
            )
    return '<div class="pattern">' + "".join(parts) + "</div>"


def recipe_html(recipe):
    type_color = TYPE_COLORS[recipe["type"]]
    type_label = TYPE_LABELS[recipe["type"]]
    return f"""
    <article class="recipe" style="--tc:{type_color}">
      {pattern_html(recipe["p"], recipe["cells"], recipe["bi"])}
      <div class="recipe-body">
        <div class="ingredients">{chips(recipe["cells"], recipe["cells"][recipe["bi"]])}</div>
        <div class="result">
          <div class="result-head">
            <span class="type-badge" style="background:{rgba(type_color, 0.16)};color:{type_color}">{type_label}</span>
            <span class="result-name">{html.escape(recipe["name"])}</span>
          </div>
          <div class="effect">{html.escape(recipe["effect"])}</div>
        </div>
      </div>
    </article>
    """


CSS = """
@page { size: 3200px 6000px; margin: 0; }
* { box-sizing: border-box; }
html, body { margin: 0; padding: 0; background: #0d0f13; }
body {
  width: 3200px;
  color: #f2e6d0;
  font-family: "Microsoft YaHei", "Noto Sans SC", "Segoe UI", sans-serif;
  -webkit-font-smoothing: antialiased;
}
.poster {
  width: 3200px;
  padding: 56px 64px 64px;
  background:
    radial-gradient(1200px 620px at 12% 0%, rgba(194, 130, 72, .20), transparent 70%),
    radial-gradient(900px 500px at 90% 0%, rgba(90, 130, 140, .10), transparent 70%),
    #0d0f13;
}
.kicker {
  display: inline-block;
  font-size: 15px;
  letter-spacing: 4px;
  color: #c9a86a;
  border: 1px solid #3a3324;
  background: rgba(201, 168, 106, .08);
  padding: 7px 14px;
  border-radius: 999px;
  margin-bottom: 22px;
}
h1 {
  margin: 0;
  font-size: 68px;
  line-height: 1.05;
  letter-spacing: 2px;
  color: #f6ead4;
  font-weight: 800;
}
.subtitle {
  margin-top: 14px;
  font-size: 25px;
  color: #c9a86a;
  letter-spacing: 3px;
}
.meta {
  margin-top: 12px;
  font-size: 16px;
  color: #8f98a3;
  letter-spacing: 1px;
}
.rulebar {
  margin-top: 30px;
  display: flex;
  flex-wrap: wrap;
  gap: 10px;
}
.rulebar span {
  font-size: 15px;
  color: #d8cbb6;
  border: 1px solid #343b45;
  background: rgba(255, 255, 255, .025);
  padding: 8px 14px;
  border-radius: 8px;
}
.legend {
  margin-top: 22px;
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 14px 20px;
  padding-top: 20px;
  border-top: 1px solid #262b33;
}
.legend-title {
  font-size: 13px;
  color: #77808b;
  letter-spacing: 2px;
  margin-right: 2px;
}
.legend-item {
  display: inline-flex;
  align-items: center;
  gap: 7px;
  font-size: 15px;
  color: #cfc4b3;
}
.legend-item i {
  width: 10px;
  height: 10px;
  border-radius: 50%;
  display: inline-block;
}
.type-badge {
  font-size: 11px;
  padding: 3px 8px;
  border-radius: 999px;
  font-weight: 700;
  letter-spacing: 1px;
}
.section {
  margin-top: 44px;
}
.section-head {
  display: flex;
  align-items: baseline;
  gap: 16px;
  margin-bottom: 18px;
  padding-bottom: 12px;
  border-bottom: 1px solid #2a3039;
}
.section-head h2 {
  margin: 0;
  font-size: 32px;
  color: #f2e6d0;
  letter-spacing: 1px;
}
.section-count {
  font-size: 16px;
  color: #0d0f13;
  background: #c9a86a;
  border-radius: 999px;
  padding: 3px 10px;
  font-weight: 700;
}
.section-desc {
  font-size: 15px;
  color: #8f98a3;
}
.grid {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 20px;
}
.recipe {
  background: linear-gradient(180deg, rgba(255,255,255,.025), rgba(255,255,255,0)) , #171a20;
  border: 1px solid #2b313a;
  border-left: 3px solid var(--tc);
  border-radius: 14px;
  padding: 18px;
  display: grid;
  grid-template-columns: 120px minmax(0, 1fr);
  gap: 18px;
  min-height: 178px;
  break-inside: avoid;
}
.pattern {
  display: grid;
  grid-template-columns: repeat(3, 36px);
  grid-template-rows: repeat(3, 36px);
  gap: 4px;
  align-content: start;
  padding-top: 2px;
}
.cell {
  width: 36px;
  height: 36px;
  border-radius: 6px;
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 14px;
  font-weight: 800;
  color: #fff;
  text-shadow: 0 1px 2px rgba(0,0,0,.45);
}
.cell.empty {
  background: #12151a;
  border: 1px solid #262c34;
}
.cell.filled {
  border: 1px solid rgba(255,255,255,.18);
  box-shadow: inset 0 0 0 1px rgba(0,0,0,.12);
}
.cell.base {
  outline: 2px solid #ffd37a;
  outline-offset: 1px;
  position: relative;
}
.cell.base::after {
  content: "基";
  position: absolute;
  right: 2px;
  bottom: 1px;
  font-size: 8px;
  color: #1b1408;
  background: #ffd37a;
  border-radius: 3px;
  padding: 0 2px;
  line-height: 10px;
  text-shadow: none;
}
.recipe-body {
  min-width: 0;
  display: flex;
  flex-direction: column;
  justify-content: space-between;
  gap: 10px;
}
.ingredients {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
}
.chip {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  font-size: 14px;
  color: #d8cbb6;
  background: #20242b;
  border: 1px solid #343b45;
  padding: 5px 9px;
  border-radius: 7px;
  white-space: nowrap;
}
.chip i {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  display: inline-block;
}
.chip.base {
  border-color: #c9a86a;
  color: #f2e0bc;
  background: rgba(201, 168, 106, .10);
}
.result {
  border-top: 1px solid #2b313a;
  padding-top: 9px;
}
.result-head {
  display: flex;
  align-items: center;
  gap: 9px;
  flex-wrap: wrap;
}
.result-name {
  font-size: 22px;
  font-weight: 800;
  color: #f6ead4;
  letter-spacing: .5px;
}
.effect {
  margin-top: 6px;
  font-size: 15px;
  line-height: 1.55;
  color: #b9b0a2;
}
.footer {
  margin-top: 40px;
  padding-top: 18px;
  border-top: 1px solid #2a3039;
  display: flex;
  justify-content: space-between;
  gap: 20px;
  font-size: 14px;
  color: #77808b;
}
.footer b { color: #c9a86a; font-weight: 600; }
"""


def build_html():
    legend = "".join(
        f'<span class="legend-item"><i style="background:{color}"></i>{name}</span>'
        for name, color in MATERIAL_COLORS.items()
        if name in {"木", "石", "热油", "火药", "皮革", "麻绳", "铁片", "毒药", "雷石"}
    )
    sections_html = []
    total = 0
    for section in SECTIONS:
        total += len(section["recipes"])
        cards = "".join(recipe_html(r) for r in section["recipes"])
        sections_html.append(
            f"""
            <section class="section">
              <div class="section-head">
                <h2>{html.escape(section["title"])}</h2>
                <span class="section-count">{len(section["recipes"])}</span>
                <span class="section-desc">{html.escape(section["desc"])}</span>
              </div>
              <div class="grid">{cards}</div>
            </section>
            """
        )

    return f"""<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<title>铸融工匠 · 合成表</title>
<style>{CSS}</style>
</head>
<body>
<div class="poster">
  <div class="kicker">CARD_REFERENCE v1.3</div>
  <h1>铸融工匠 · 合成表</h1>
  <div class="subtitle">低卡是阵材 · 摆法决定产物</div>
  <div class="meta">第一章 + 扩展 · {total} 个合成产物 · 3×3 阵式</div>

  <div class="rulebar">
    <span>3×3 · 八向相邻</span>
    <span>旋转 / 镜像都算</span>
    <span>每回合熔合 1 次 · 1 精力</span>
    <span>产物 0 费 · 冷却 1 回合 · 战斗内临时</span>
    <span>十字 / 斜十字每场限 1 次</span>
  </div>

  <div class="legend">
    <span class="legend-title">材料</span>
    {legend}
    <span class="legend-title">产物</span>
    <span class="type-badge" style="background:rgba(217,105,79,.16);color:#d9694f">攻击</span>
    <span class="type-badge" style="background:rgba(111,168,201,.16);color:#6fa8c9">防御</span>
    <span class="type-badge" style="background:rgba(127,199,179,.16);color:#7fc7b3">技巧</span>
    <span class="legend-title">注意</span>
    <span class="legend-item">火系按油 / 燃规则结算；毒药按实际伤害施毒</span>
  </div>

  {''.join(sections_html)}

  <div class="footer">
    <span>来源：<b>CARD_REFERENCE.md v1.3</b> · 第一章 + 扩展</span>
    <span>数值为首版基准，最终以实战与模拟为准</span>
  </div>
</div>
</body>
</html>
"""


def crop_bottom(path):
    img = Image.open(path).convert("RGB")
    bg = (13, 15, 19)
    last = 0
    for y in range(img.height - 1, -1, -1):
        found = False
        for x in range(0, img.width, 6):
            r, g, b = img.getpixel((x, y))
            if abs(r - bg[0]) + abs(g - bg[1]) + abs(b - bg[2]) > 18:
                found = True
                break
        if found:
            last = y
            break
    if last:
        img = img.crop((0, 0, img.width, min(img.height, last + 56)))
    img.save(path, "PNG")
    return img.size


def main():
    HTML_PATH.write_text(build_html(), encoding="utf-8")
    cmd = [
        CHROME,
        "--headless=new",
        "--disable-gpu",
        "--hide-scrollbars",
        "--no-first-run",
        "--no-default-browser-check",
        "--force-device-scale-factor=1",
        "--window-size=3200,7000",
        "--virtual-time-budget=6000",
        f"--screenshot={PNG_PATH}",
        HTML_PATH.as_uri(),
    ]
    result = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
    if result.returncode != 0:
        raise SystemExit(f"Chrome screenshot failed: {result.returncode}\n{result.stderr}")
    if not PNG_PATH.exists():
        raise SystemExit("Screenshot was not created")
    size = crop_bottom(PNG_PATH)
    print(f"Rendered {HTML_PATH}")
    print(f"Rendered {PNG_PATH} {size[0]}x{size[1]}")


if __name__ == "__main__":
    main()
