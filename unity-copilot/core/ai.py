"""模型接入层：OpenAI 兼容协议。

为什么不直接调 WorkBuddy 内置通道：
那是一个绑定会话的本地代理（127.0.0.1:60628 + session token），
外部进程请求被拒（实测 401），且 token 随会话失效。
做长期工具必须走标准协议，用户随时能换端点。

默认模型 deepseek-flash（DeepSeek-V4.1-Flash-1017）同时具备文本推理与
原生图像理解，因此一个模型就能覆盖"读代码 + 看截图"，不需要双模型。
vision_model 仍然保留，是为了接别家端点时能把看图任务分出去。

两个必须显式处理的 DeepSeek 特性：
1. 思考模式默认开启，且思考期间 temperature 无效。
   陪伴型工具的自动巡检必须关掉它（reason="auto" 会选 off），否则
   用户每次保存文件都要等十几秒才看到建议。
2. 旧模型名 deepseek-chat / deepseek-reasoner 已于 2026-07-24 弃用，
   新代码不要再写。
"""

from __future__ import annotations

import base64
import json
import re
import socket
import urllib.error
import urllib.request
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from typing import Callable, Iterator

DEFAULT_BASE = "https://api.deepseek.com"
DEFAULT_MODEL = "deepseek-flash"

# 判断模型名是否可能支持图像输入。宁可漏判让用户手动开，也不要误判后静默丢图。
# 注意 deepseek-v4-pro 不支持图像，只有 flash 系才支持。
_VISION_HINTS = re.compile(
    r"(vl|vision|visual|gpt-4o|gpt-4\.1|gpt-5|o4|claude|gemini|glm-4v|glm-4\.\dv|"
    r"qwen.*vl|llava|moondream|minicpm-v|internvl|pixtral|molmo|smolvlm|gemma3|"
    r"deepseek-(flash|v4-flash|v4\.1-flash))",
    re.IGNORECASE)


def looks_multimodal(model: str) -> bool:
    return bool(model and _VISION_HINTS.search(model))


# 思考档位对应的额外 token 配额（不含正文预算）。实测 low 一般 200-600，
# high 在复杂诊断上会到 2-3k，留一倍余量但不高到白烧钱。
REASONING_ALLOWANCE = {"low": 1024, "high": 4096, "max": 8192}


# DeepSeek 官方价目（人民币元 / 百万 tokens），元组为 (空闲, 高峰)。
# 空谷时段是高峰的一半；缓存命中比未命中便宜 50 倍，所以长 system prompt
# 放在最前面能让重复部分命中缓存，成本会掉一个数量级。
PRICING_CNY: dict[str, dict[str, tuple[float, float]]] = {
    "deepseek-flash":   {"hit": (0.02, 0.04), "miss": (1.0, 2.0),  "out": (4.0, 8.0)},
    "deepseek-v4-pro":  {"hit": (0.15, 0.30), "miss": (4.5, 9.0),  "out": (13.5, 27.0)},
}


def is_peak_now(now: datetime | None = None) -> bool:
    """高峰时段：北京时间周一至周五 9:00-12:00、14:00-18:00（不含法定节假日）。"""
    bj = (now or datetime.now(timezone.utc)).astimezone(timezone(timedelta(hours=8)))
    if bj.weekday() >= 5:
        return False
    return 9 <= bj.hour < 12 or 14 <= bj.hour < 18


def estimate_cost(model: str, usage: dict) -> float | None:
    """按 usage 估算本次调用的花费（元）。不认识的模型返回 None。"""
    price = PRICING_CNY.get((model or "").strip().lower())
    if not price or not usage:
        return None
    idx = 1 if is_peak_now() else 0
    hit = usage.get("prompt_cache_hit_tokens") or 0
    total_in = usage.get("prompt_tokens") or 0
    miss = usage.get("prompt_cache_miss_tokens")
    if miss is None:
        miss = max(total_in - hit, 0)
    out = usage.get("completion_tokens") or 0
    return round(
        (hit / 1e6) * price["hit"][idx]
        + (miss / 1e6) * price["miss"][idx]
        + (out / 1e6) * price["out"][idx],
        6,
    )


def _usage_stats(raw: dict | None, model: str) -> dict:
    """把服务端 usage 归一化成前端能直接展示的形状。"""
    if not raw:
        return {"tokens": {}, "cost_cny": None}
    reasoning = ((raw.get("completion_tokens_details") or {}).get("reasoning_tokens")) or 0
    tokens = {
        "in": raw.get("prompt_tokens") or 0,
        "out": raw.get("completion_tokens") or 0,
        "cache_hit": raw.get("prompt_cache_hit_tokens") or 0,
        "reasoning": reasoning,
    }
    return {"tokens": tokens, "cost_cny": estimate_cost(model, raw)}


class AIError(RuntimeError):
    def __init__(self, msg: str, *, kind: str = "error", status: int = 0):
        super().__init__(msg)
        self.kind = kind
        self.status = status


@dataclass
class AIConfig:
    base_url: str = DEFAULT_BASE
    api_key: str = ""
    model: str = DEFAULT_MODEL
    vision_model: str = ""
    temperature: float = 0.4
    max_tokens: int = 1200
    stream: bool = True
    vision_enabled: bool = True
    # auto=交给服务端默认（DeepSeek 默认开思考）；off=关闭；low/high/max=显式开且定档
    thinking: str = "auto"

    @property
    def chat_url(self) -> str:
        b = (self.base_url or DEFAULT_BASE).rstrip("/")
        if b.endswith("/chat/completions"):
            return b
        if b.endswith("/v1"):
            return b + "/chat/completions"
        return b + "/v1/chat/completions"

    @property
    def models_url(self) -> str:
        b = (self.base_url or DEFAULT_BASE).rstrip("/")
        if b.endswith("/v1"):
            return b + "/models"
        return b + "/v1/models"

    def effective_vision_model(self) -> str:
        """实际用于看图的模型名。空字符串表示不看图。"""
        if not self.vision_enabled:
            return ""
        if self.vision_model.strip():
            return self.vision_model.strip()
        # 没单独配视觉模型时，只有当主模型本身像多模态才用它
        if looks_multimodal(self.model):
            return self.model
        return ""

    def thinking_body(self, level: str | None = None) -> dict:
        """把 thinking 偏好翻译成请求体字段。

        level 为单次调用覆盖（"off"/"low"/"high"/"max"），None 用全局配置。
        非 DeepSeek 端点会忽略未知字段，所以统一发送是安全的。
        """
        lv = (level or self.thinking or "auto").strip().lower()
        if lv in ("", "auto", "default", "none"):
            return {}
        if lv in ("off", "disabled", "false", "0"):
            return {"thinking": {"type": "disabled"}}
        if lv in ("low", "high", "max"):
            return {"thinking": {"type": "enabled"}, "reasoning_effort": lv}
        return {}

    def max_tokens_for(self, level: str | None = None) -> int:
        """实际发给服务端的 max_tokens。

        这里有个坑：DeepSeek 的 max_tokens 把思维链算在 completion_tokens 里，
        思考被截断时正文就是空的（实测 out=1200 全是 reasoning，卡片一片空白）。
        所以要把 max_tokens 当作"正文预算"，再额外给思考留配额。
        """
        lv = (level or self.thinking or "auto").strip().lower()
        if lv in ("off", "disabled", "false", "0"):
            return self.max_tokens
        if lv in ("", "auto", "default", "none"):
            lv = "high"     # 不写 reasoning_effort 时服务端默认 high
        return self.max_tokens + REASONING_ALLOWANCE.get(lv, 4096)

    def thinking_on(self, level: str | None = None) -> bool:
        lv = (level or self.thinking or "auto").strip().lower()
        return lv not in ("off", "disabled", "false", "0")

    def to_public(self) -> dict:
        return {
            "base_url": self.base_url,
            "model": self.model,
            "vision_model": self.vision_model,
            "vision_enabled": self.vision_enabled,
            "thinking": self.thinking,
            "has_key": bool(self.api_key),
            "key_tail": ("••••" + self.api_key[-4:]) if self.api_key else "",
            "temperature": self.temperature,
            "max_tokens": self.max_tokens,
            "stream": self.stream,
            "effective_vision": self.effective_vision_model(),
            "vision_reason": self._vision_reason(),
        }

    def _vision_reason(self) -> str:
        if not self.vision_enabled:
            return "已关闭看图"
        vm = self.effective_vision_model()
        if not vm:
            if looks_multimodal(self.model):
                return f"使用主模型 {self.model} 看图"
            return (f"{self.model} 不支持图像输入，当前为纯上下文模式。"
                    f"如需看图请改用 deepseek-flash，或单独填写视觉模型")
        if vm == self.model:
            return f"{self.model} 同时负责看图与推理"
        return f"用 {vm} 看图，{self.model} 写建议"


def _headers(cfg: AIConfig) -> dict:
    h = {"Content-Type": "application/json", "Accept": "application/json"}
    if cfg.api_key:
        h["Authorization"] = f"Bearer {cfg.api_key}"
    return h


def _err_text(e: urllib.error.HTTPError) -> str:
    try:
        body = e.read().decode("utf-8", "replace")
    except Exception:
        body = ""
    try:
        j = json.loads(body)
        msg = (j.get("error") or {}).get("message") if isinstance(j.get("error"), dict) else j.get("error")
        if msg:
            return str(msg)[:300]
    except Exception:
        pass
    return (body or e.reason or "")[:300]


def _classify(status: int, msg: str) -> AIError:
    low = (msg or "").lower()
    if status == 401 or "invalid api key" in low or "unauthorized" in low:
        return AIError("API Key 无效或未填写", kind="auth", status=status)
    if status == 402 or "insufficient" in low or "balance" in low:
        return AIError("账户余额不足", kind="quota", status=status)
    if status == 429:
        return AIError("触发限流，稍后再试", kind="rate", status=status)
    if status == 404 or "model" in low and "not found" in low:
        return AIError(f"模型不存在或端点路径不对：{msg}", kind="model", status=status)
    if status >= 500:
        return AIError(f"服务端错误（{status}）：{msg}", kind="server", status=status)
    return AIError(f"请求失败（{status}）：{msg}", kind="http", status=status)


def list_models(cfg: AIConfig, timeout: float = 12) -> list[str]:
    req = urllib.request.Request(cfg.models_url, headers=_headers(cfg))
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            data = json.loads(r.read().decode("utf-8", "replace"))
        items = data.get("data") or data.get("models") or []
        out = []
        for it in items:
            if isinstance(it, dict):
                mid = it.get("id") or it.get("name") or it.get("model")
                if mid:
                    out.append(str(mid))
            elif isinstance(it, str):
                out.append(it)
        return sorted(set(out))
    except urllib.error.HTTPError as e:
        raise _classify(e.code, _err_text(e))
    except Exception as e:
        raise AIError(f"连不上 {cfg.base_url}：{e}", kind="network")


def _build_content(text: str, images: list[bytes] | None) -> str | list:
    if not images:
        return text
    parts: list[dict] = [{"type": "text", "text": text}]
    for b in images:
        b64 = base64.b64encode(b).decode("ascii")
        parts.append({
            "type": "image_url",
            "image_url": {"url": f"data:image/jpeg;base64,{b64}", "detail": "high"},
        })
    return parts


def chat_once(cfg: AIConfig, messages: list[dict], *, model: str | None = None,
              images: list[bytes] | None = None, timeout: float = 120,
              level: str | None = None, stats: dict | None = None,
              max_tokens: int | None = None) -> str:
    """非流式，返回完整文本。"""
    msgs = list(messages)
    if images:
        model = model or cfg.effective_vision_model() or cfg.model
        last = msgs[-1]
        c = last.get("content")
        if isinstance(c, str):
            last = {**last, "content": _build_content(c, images)}
            msgs[-1] = last
    body = {
        "model": model or cfg.model,
        "messages": msgs,
        "temperature": cfg.temperature,
        "max_tokens": max_tokens or cfg.max_tokens_for(level),
        "stream": False,
    }
    body.update(cfg.thinking_body(level))
    req = urllib.request.Request(cfg.chat_url, data=json.dumps(body).encode("utf-8"),
                                 headers=_headers(cfg), method="POST")
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            data = json.loads(r.read().decode("utf-8", "replace"))
    except urllib.error.HTTPError as e:
        raise _classify(e.code, _err_text(e))
    except socket.timeout:
        raise AIError("模型响应超时", kind="timeout")
    except Exception as e:
        raise AIError(f"请求异常：{e}", kind="network")
    if stats is not None:
        stats.update(_usage_stats(data.get("usage"), model or cfg.model))
    try:
        ch = data["choices"][0]
        text = ch["message"]["content"] or ""
    except Exception:
        raise AIError(f"响应格式不认识：{str(data)[:200]}", kind="format")
    if not text.strip() and ch.get("finish_reason") == "length":
        raise AIError(
            "思考把输出额度用完了，正文一个字都没剩。"
            "把设置里的 max_tokens 调大，或把思考档改成 off/low。",
            kind="length")
    return text


def chat_stream(cfg: AIConfig, messages: list[dict], *, model: str | None = None,
                images: list[bytes] | None = None,
                timeout: float = 180, level: str | None = None,
                stats: dict | None = None,
                on_reasoning: Callable[[str], None] | None = None,
                max_tokens: int | None = None) -> Iterator[str]:
    """流式，逐块 yield 文本增量。

    stats 会回填 {tokens, cost_cny}，用于在界面上显示这次分析花了多少钱。
    on_reasoning 拿的是思维链增量（reasoning_content），只用来做进度提示，
    不混进正文——混进去会污染后面 parse_suggestions 的 JSON 解析。
    """
    msgs = list(messages)
    if images:
        model = model or cfg.effective_vision_model() or cfg.model
        last = msgs[-1]
        c = last.get("content")
        if isinstance(c, str):
            msgs[-1] = {**last, "content": _build_content(c, images)}

    eff_model = model or cfg.model
    body = {
        "model": eff_model,
        "messages": msgs,
        "temperature": cfg.temperature,
        "max_tokens": max_tokens or cfg.max_tokens_for(level),
        "stream": True,
        "stream_options": {"include_usage": True},
    }
    body.update(cfg.thinking_body(level))
    req = urllib.request.Request(cfg.chat_url, data=json.dumps(body).encode("utf-8"),
                                 headers=_headers(cfg), method="POST")
    try:
        resp = urllib.request.urlopen(req, timeout=timeout)
    except urllib.error.HTTPError as e:
        # 少数 OpenAI 兼容端点不认 stream_options，去掉它重试一次
        if e.code == 400 and "stream_options" in _err_text(e).lower():
            body.pop("stream_options", None)
            req = urllib.request.Request(cfg.chat_url,
                                         data=json.dumps(body).encode("utf-8"),
                                         headers=_headers(cfg), method="POST")
            try:
                resp = urllib.request.urlopen(req, timeout=timeout)
            except urllib.error.HTTPError as e2:
                raise _classify(e2.code, _err_text(e2))
        else:
            raise _classify(e.code, _err_text(e))
    except socket.timeout:
        raise AIError("模型响应超时", kind="timeout")
    except Exception as e:
        raise AIError(f"请求异常：{e}", kind="network")

    raw_usage: dict | None = None
    finish = ""
    got_text = False
    try:
        for raw in resp:
            line = raw.decode("utf-8", "replace").strip()
            if not line or not line.startswith("data:"):
                continue
            payload = line[5:].strip()
            if payload == "[DONE]":
                break
            try:
                j = json.loads(payload)
            except Exception:
                continue
            if j.get("usage"):
                raw_usage = j["usage"]      # 通常出现在最后一个 chunk
            choices = j.get("choices") or []
            if not choices:
                continue
            if choices[0].get("finish_reason"):
                finish = choices[0]["finish_reason"]
            delta = choices[0].get("delta") or {}
            rc = delta.get("reasoning_content")
            if rc and on_reasoning:
                on_reasoning(rc)
            piece = delta.get("content")
            if piece:
                got_text = True
                yield piece
            # 有些实现把错误塞在流里
            if j.get("error"):
                err = j["error"]
                msg = err.get("message") if isinstance(err, dict) else str(err)
                raise AIError(f"流内错误：{msg}", kind="stream")
        if finish == "length":
            # 思考吃光了配额时正文是空的，必须明确报错，不能让界面显示一张空白卡
            if not got_text:
                raise AIError(
                    "思考把输出额度用完了，正文一个字都没剩。"
                    "把设置里的 max_tokens 调大，或把思考档改成 off/low。",
                    kind="length")
            yield "\n\n（输出达到长度上限，后面的内容被截断）"
    finally:
        try:
            resp.close()
        except Exception:
            pass
        if stats is not None:
            stats.update(_usage_stats(raw_usage, eff_model))


def complete(cfg: AIConfig, messages: list[dict], *,
             on_delta: Callable[[str], None] | None = None,
             model: str | None = None, images: list[bytes] | None = None,
             level: str | None = None, stats: dict | None = None,
             on_reasoning: Callable[[str], None] | None = None,
             max_tokens: int | None = None) -> str:
    """统一入口：能流就流，不能流就一次性返回。"""
    stats = stats if stats is not None else {}
    if not cfg.stream:
        text = chat_once(cfg, messages, model=model, images=images,
                         level=level, stats=stats, max_tokens=max_tokens)
        if on_delta:
            on_delta(text)
        return text
    buf: list[str] = []
    try:
        for piece in chat_stream(cfg, messages, model=model, images=images,
                                 level=level, stats=stats,
                                 on_reasoning=on_reasoning,
                                 max_tokens=max_tokens):
            buf.append(piece)
            if on_delta:
                on_delta(piece)
        return "".join(buf)
    except AIError:
        raise
    except Exception as e:
        raise AIError(f"流式读取中断：{e}", kind="stream")
