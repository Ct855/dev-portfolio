'use strict';

const $ = (id) => document.getElementById(id);
const el = (tag, cls, html) => {
  const n = document.createElement(tag);
  if (cls) n.className = cls;
  if (html != null) n.innerHTML = html;
  return n;
};
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => (
  { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

let STATE = null;
let paused = false;
let analyzing = false;
let lastEventSeq = 0;
let feedItems = [];
let keyDirty = false;

/* ---------------------------------------------------------------- 网络 */

async function api(path, body) {
  const opt = body === undefined ? {} : {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  };
  const r = await fetch(path, opt);
  let j;
  try { j = await r.json(); } catch { j = { ok: false, error: `HTTP ${r.status}` }; }
  if (!r.ok && j.error === undefined) j.error = `HTTP ${r.status}`;
  return j;
}

function toast(msg, kind = '') {
  const t = el('div', 'toast ' + kind, esc(msg));
  $('toastWrap').appendChild(t);
  setTimeout(() => {
    t.style.opacity = '0';
    t.style.transition = 'opacity .25s';
    setTimeout(() => t.remove(), 260);
  }, 3200);
}

/* ---------------------------------------------------------------- 状态 */

async function refreshState() {
  try {
    const s = await api('/api/state');
    STATE = s;
    renderChrome(s);
    renderContext(s);
    maybeOnboard(s);
  } catch (e) {
    /* 服务断线时静默，下轮再试 */
  }
}

function renderChrome(s) {
  const proj = s.project;
  $('projName').textContent = proj ? proj.name : '未选择项目';
  $('projDot').className = 'dot ' + (proj ? (proj.version_match ? 'ok' : 'warn') : 'gray');
  $('projSlot').title = proj ? proj.path : '';

  const u = s.unity || {};
  const ud = $('unityDot');
  const ut = $('unityText');
  if (u.open) {
    ud.className = 'dot ok';
    ut.textContent = 'Unity 已打开';
  } else if (u.in_use) {
    ud.className = 'dot warn';
    ut.textContent = 'Unity 运行中（无窗口）';
  } else {
    ud.className = 'dot gray';
    ut.textContent = 'Unity 未打开';
  }

  const b = s.bridge;
  const bd = $('bridgeDot');
  const bt = $('bridgeText');
  if (b) {
    // Unity 失焦后主线程 tick 会降频，状态可能滞后几十秒，这是编辑器行为不是故障
    const stale = b.stale_s > 45;
    bd.className = 'dot ' + (stale ? 'warn' : (b.is_playing ? 'live' : 'ok'));
    bt.textContent = b.is_playing
      ? (b.is_paused ? 'Play（暂停）' : 'Play 中')
      : (stale ? '桥接超时' : '编辑模式');
  } else {
    bd.className = 'dot gray';
    bt.textContent = '无桥接';
  }

  const ai = s.config?.ai;
  if (ai) {
    $('visionHint').textContent = ai.vision_reason || '';
  }
}

function renderContext(s) {
  const box = $('ctxBody');
  const b = s.bridge;
  const proj = s.project;
  if (!proj) {
    box.innerHTML = '<p class="empty-hint">选择项目后显示</p>';
    return;
  }
  const rows = [];
  const row = (k, v) => rows.push(
    `<div class="ctx-row"><div class="ctx-k">${esc(k)}</div><div class="ctx-v">${v}</div></div>`);

  row('项目', `<code>${esc(proj.name)}</code>`
    + (proj.version ? `<span class="tagline">${esc(proj.version)}</span>` : ''));

  // 让用户看见"AI 手里到底有什么"，而不是凭感觉猜它有没有读项目
  if (s.brief) {
    const kb = Math.round((s.brief.bytes || 0) / 1024);
    const rules = s.brief.rules
      ? `<span class="ok">${s.brief.rules} 条设计约定</span>`
      : '<span class="warn">没写设计约定</span>';
    row('AI 手里', `<code>${s.brief.scripts || 0}</code> 个脚本 · ${kb} KB<br>${rules}`);
  }

  if (b) {
    const mode = b.is_playing
      ? `<span class="${b.is_paused ? 'warn' : 'ok'}">Play${b.is_paused ? '（暂停）' : ' 运行中'}</span>`
      : '<span>编辑模式</span>';
    row('状态', mode + (b.is_compiling ? ' <span class="warn">编译中</span>' : ''));
    if (b.scene) row('场景', esc(b.scene));
    if (b.selection?.length) {
      row('选中', b.selection.map((x) => `<code>${esc(x)}</code>`).join('<br>'));
    }
    if (b.compile_issues) {
      row('编译', `<span class="bad">${b.compile_issues} 个问题</span>`);
    }
    if (b.console_recent) row('控制台', `${b.console_recent} 条缓存`);
  } else {
    row('状态', '<span class="warn">无桥接，看不到场景与 Play 状态</span>');
  }

  if (b?.recent_scripts?.length) {
    row('最近改动', b.recent_scripts.slice(0, 4)
      .map((p) => `<code>${esc(p.split('/').pop())}</code>`).join('<br>'));
  }

  if (s.compile_issues?.length) {
    row('编译', s.compile_issues.slice(0, 3).map((e) =>
      `<span class="bad">${esc(e.code)}</span> `
      + `<code>${esc(e.file.split('/').pop())}:${e.line}</code>`).join('<br>'));
  }

  box.innerHTML = rows.join('');
  $('ctxTime').textContent = new Date().toLocaleTimeString('zh-CN', { hour12: false });
}

/* ---------------------------------------------------------------- 预览 */

let previewTimer = null;

function schedulePreview() {
  clearTimeout(previewTimer);
  const tick = async () => {
    if (!paused && !document.hidden) await loadPreview();
    previewTimer = setTimeout(tick, 3000);
  };
  tick();
}

function loadPreview() {
  return new Promise((resolve) => {
    const probe = new Image();
    probe.onload = () => {
      const img = $('preview');
      img.src = probe.src;
      img.classList.add('on');
      $('previewEmpty').classList.add('hide');
      const now = Date.now();
      $('shotInfo').textContent = `${probe.naturalWidth}×${probe.naturalHeight} · ${new Date(now).toLocaleTimeString('zh-CN', { hour12: false })}`;
      resolve(true);
    };
    probe.onerror = () => {
      $('preview').classList.remove('on');
      $('previewEmpty').classList.remove('hide');
      $('shotInfo').textContent = '—';
      const p = STATE?.project;
      $('peText').textContent = !p ? '先选择一个 Unity 项目'
        : (STATE?.unity?.loading
            ? `Unity 正在加载（${STATE.unity.loading_title || '请稍等'}）`
            : (STATE?.unity?.open ? '截图失败，切到全屏模式试试' : '等待 Unity 窗口出现'));
      resolve(false);
    };
    probe.src = '/api/preview?t=' + Date.now();
  });
}

/* ---------------------------------------------------------------- 分析 */

async function analyze({ question = '', reason = 'manual', label = '' } = {}) {
  if (analyzing) return;
  if (!STATE?.project) { toast('先选一个 Unity 项目', 'bad'); return; }
  if (!STATE?.config?.ai?.has_key) {
    toast('还没填 API Key，点右上角齿轮', 'bad');
    openDrawer();
    return;
  }

  analyzing = true;
  const btn = $('btnCheck');
  btn.disabled = true;
  btn.textContent = '分析中…';

  // 先把"我问了什么"落到对话里。不带这一步，回答就成了凭空冒出来的卡片，
  // 翻历史时完全想不起当时问的是哪句话。
  const q = question.trim();
  if (q) addUserMsg(q);
  else addOriginTag(reason, label);

  const withShot = $('withShot').checked;
  const bubble = el('div', 'stream-card');
  bubble.innerHTML = '<div class="stream-think hide"></div><div class="stream-text"></div>';
  const textNode = bubble.querySelector('.stream-text');
  const thinkNode = bubble.querySelector('.stream-think');
  $('feed').appendChild(bubble);
  scrollFeed({ force: true, smooth: true });

  let acc = '';
  try {
    const res = await fetch('/api/analyze/stream', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ question, reason, label, with_shot: withShot }),
    });
    if (!res.ok) {
      const j = await res.json().catch(() => ({}));
      throw new Error(j.error || `HTTP ${res.status}`);
    }
    const reader = res.body.getReader();
    const dec = new TextDecoder();
    let buf = '';
    let donePayload = null;

    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      buf += dec.decode(value, { stream: true });
      let idx;
      while ((idx = buf.indexOf('\n\n')) >= 0) {
        const raw = buf.slice(0, idx);
        buf = buf.slice(idx + 2);
        let ev = 'message', data = '';
        for (const line of raw.split('\n')) {
          if (line.startsWith('event:')) ev = line.slice(6).trim();
          else if (line.startsWith('data:')) data += line.slice(5).trim();
        }
        if (!data) continue;
        let j = {};
        try { j = JSON.parse(data); } catch { continue; }

        if (ev === 'delta') {
          acc += j.text || '';
          textNode.textContent = acc;
          thinkNode.classList.add('hide');
          scrollFeed();
        } else if (ev === 'think') {
          thinkNode.classList.remove('hide');
          thinkNode.textContent = `正在想…（已推理 ${j.chars || 0} 字）`;
        } else if (ev === 'shot') {
          if (j.ok) $('shotInfo').textContent = `截图已发送 ${j.width}×${j.height}`;
        } else if (ev === 'done') {
          donePayload = j;
        } else if (ev === 'error') {
          throw new Error(j.message || '分析失败');
        }
      }
    }

    bubble.remove();
    if (donePayload) {
      if (donePayload.cards?.length) {
        addCards(donePayload.cards.map((c) => ({ ...c, meta: donePayload.meta })));
        toast(`给出 ${donePayload.cards.length} 条建议 · ${costLine(donePayload.meta)}`, 'ok');
      } else if (q) {
        // 问了一句、模型用白话答的：原文得留在对话里，不然只有一条提问孤零零挂着
        addAiGroup(renderAnswer(donePayload.text || acc));
        scrollFeed({ smooth: true });
      } else {
        showQuiet(donePayload.meta);
      }
    }
  } catch (e) {
    bubble.remove();
    toast(e.message || String(e), 'bad');
  } finally {
    analyzing = false;
    btn.disabled = false;
    btn.innerHTML = '<svg viewBox="0 0 24 24" width="14" height="14" fill="none" stroke="currentColor" stroke-width="2"><path d="M20 11A8 8 0 1 0 12 20M20 5v6h-6"/></svg> 现在看看';
    refreshState();
  }
}

/** 把一次调用的耗时/花费压成一行短标签，让用户对自己的开销有感觉 */
function costLine(meta) {
  if (!meta) return '';
  const bits = [];
  if (meta.elapsed_s != null) bits.push(`${meta.elapsed_s}s`);
  if (meta.thinking === 'off') bits.push('直答');
  if (meta.cost_cny != null) bits.push(`¥${meta.cost_cny.toFixed(4)}`);
  const tk = meta.tokens || {};
  if (tk.out) bits.push(`${tk.out} tok`);
  return bits.join(' · ');
}

function showQuiet(meta) {
  const line = costLine(meta);
  const n = el('div', 'quiet-note',
    line ? `看起来没问题 —— 有情况我会说  ·  ${line}`
         : '看起来没问题 —— 有情况我会说');
  $('feed').appendChild(n);
  scrollFeed({ smooth: true });
  setTimeout(() => {
    n.style.transition = 'opacity .4s';
    n.style.opacity = '0';
    setTimeout(() => n.remove(), 420);
  }, 6000);
}

/** 用户是不是正贴着底部看最新内容 */
function nearBottom(slack = 160) {
  const f = $('feed');
  return f.scrollHeight - f.scrollTop - f.clientHeight < slack;
}

/**
 * 滚到最新一条。
 *
 * 默认只在用户本来就贴着底部时才跟 —— 他往上翻旧消息时，新内容进来
 * 不该把他拽走。流式输出每几十毫秒一次，所以默认用瞬时滚动，
 * 平滑动画会一帧都追不完，看起来像卡住。
 */
function scrollFeed(opts = {}) {
  const f = $('feed');
  const { smooth = false, force = false } = opts;
  if (!force && !nearBottom()) return;
  if (smooth) f.scrollTo({ top: f.scrollHeight, behavior: 'smooth' });
  else f.scrollTop = f.scrollHeight;
}

function fmtClock(ts) {
  const d = ts ? new Date(ts * 1000) : new Date();
  return d.toLocaleTimeString('zh-CN', { hour12: false, hour: '2-digit', minute: '2-digit' });
}

function fmtDay(ts) {
  const d = ts ? new Date(ts * 1000) : new Date();
  const now = new Date();
  const same = (a, b) => a.toDateString() === b.toDateString();
  if (same(d, now)) return '今天';
  const y = new Date(now);
  y.setDate(y.getDate() - 1);
  if (same(d, y)) return '昨天';
  return d.toLocaleDateString('zh-CN', { month: 'numeric', day: 'numeric' });
}

/* ---------------------------------------------------------------- 对话条目 */

// 初始设成今天：第一条消息如果是今天的，就不用再插一条"今天"分隔
let lastDay = fmtDay(Date.now());

/** 跨天时插一条日期分隔，不然历史连着看分不清哪天 */
function daySep(ts) {
  const d = fmtDay(ts);
  if (d === lastDay) return null;
  lastDay = d;
  return el('div', 'day-sep', `<span>${esc(d)}</span>`);
}

const REASON_TEXT = {
  manual: '手动检查',
  auto: '自动巡检',
  compile_error: '检测到编译错误',
  play_start: '进入 Play 模式',
  script_save: '脚本已保存',
  diagnose: '诊断',
};

/** 用户说的话，靠右 */
function addUserMsg(text, ts) {
  const f = $('feed');
  const sep = daySep(ts);
  if (sep) f.appendChild(sep);

  const n = el('div', 'msg-me');
  n.appendChild(el('div', 'msg-me-body', esc(text)));
  n.appendChild(el('div', 'msg-me-time', fmtClock(ts)));
  f.appendChild(n);
  $('feedEmpty')?.classList.add('hide');
  return n;
}

/** 不是用户提问、而是程序自己触发的，用一行小字说明缘由 */
function addOriginTag(reason, label, ts) {
  const f = $('feed');
  const sep = daySep(ts);
  if (sep) f.appendChild(sep);

  const why = REASON_TEXT[reason] || label || '看起来有情况';
  // 报错引起的用暖色，其余（保存脚本、进 Play、例行巡检）用绿色
  const tone = reason === 'compile_error' ? 'ot-warn' : 'ot-ok';
  const n = el('div', `origin-tag ${tone}`,
    `<span class="ot-dot"></span>${esc(why)}<span class="ot-time">${fmtClock(ts)}</span>`);
  f.appendChild(n);
  $('feedEmpty')?.classList.add('hide');
  return n;
}

/** AI 这边说的话，靠左，可能是一组卡片，也可能只有一段文字 */
function addAiGroup(node, ts) {
  const f = $('feed');
  const sep = daySep(ts);
  if (sep) f.appendChild(sep);
  f.appendChild(node);
  $('feedEmpty')?.classList.add('hide');
  return node;
}

/** 提问只换来一段白话（没有结构化卡片）时，别让这段回答消失在空气里 */
function renderAnswer(text) {
  const node = el('div', 'ai-answer');
  node.innerHTML = mdLite(text || '');
  return node;
}

/* ---------------------------------------------------------------- 卡片 */

function severityOf(card) {
  const t = (card.title || '') + ' ' + (card.body || '');
  if (/错误|失败|异常|空引用|NullReference|Missing|崩溃|报错|无法/.test(t)) return 'sev-error';
  if (/警告|warning|风险|注意|谨慎|可能/.test(t)) return 'sev-warn';
  return 'sev-info';
}

/**
 * 追加一组建议卡片。
 *
 * 以前是 prepend（新卡片插到顶部）配 scrollFeed 滚到底 —— 两个方向反着来，
 * 结果人看到的一直是最旧的那几条，新建议反而要往上翻才找得到。
 * 对话就该往下长：append + 滚到底。
 */
function addCards(cards, opts = {}) {
  if (!cards?.length) return null;
  const g = el('div', 'msg-ai');
  for (const c of cards) {
    g.appendChild(renderCard(c));
    feedItems.push(c);
  }
  addAiGroup(g, cards[0]?.ts);
  $('feedCount').textContent = feedItems.length ? String(feedItems.length) : '';
  scrollFeed({ smooth: opts.smooth !== false });
  return g;
}

function renderCard(c) {
  const sev = severityOf(c);
  const node = el('div', 'card ' + sev);

  const top = el('div', 'card-top');
  top.appendChild(el('div', 'card-bar'));
  top.appendChild(el('h4', null, esc(c.title || '观察')));
  const ts = c.ts ? new Date(c.ts * 1000) : new Date();
  const cost = c.meta?.cost_cny != null ? ` · ¥${c.meta.cost_cny.toFixed(4)}` : '';
  top.appendChild(el('span', 'card-time',
    ts.toLocaleTimeString('zh-CN', { hour12: false, hour: '2-digit', minute: '2-digit' }) + cost));
  node.appendChild(top);

  const body = el('div', 'card-body');
  body.innerHTML = mdLite(c.body || '');
  node.appendChild(body);

  if (c.refs?.length) {
    const refs = el('div', 'card-refs');
    for (const r of c.refs.slice(0, 5)) {
      const b = el('button', 'ref-btn', esc(`${shortPath(r.file)}:${r.line}`));
      b.title = r.file;
      b.onclick = () => reveal(r.file, r.line);
      refs.appendChild(b);
    }
    node.appendChild(refs);
  }

  // 「这是设计」不放悬停才出现的那排图标里 —— 用户被误判时正是要找它，
  // 藏在角落等于没有。做成卡片底部一个常驻的小按钮。
  const foot = el('div', 'card-foot');
  const dsg = el('button', 'op-design', '这是设计');
  dsg.title = '这是我故意写的，记进项目档案，以后不要再提';
  dsg.onclick = () => openDesignInput(node, c);
  foot.appendChild(dsg);
  node.appendChild(foot);

  const ops = el('div', 'card-ops');
  const cp = el('button', null, '<svg viewBox="0 0 24 24" width="12" height="12" fill="none" stroke="currentColor" stroke-width="2"><rect x="9" y="9" width="11" height="11" rx="2"/><path d="M5 15V5a2 2 0 0 1 2-2h10"/></svg>');
  cp.title = '复制';
  cp.onclick = () => {
    navigator.clipboard.writeText(`${c.title}\n\n${c.body}`).then(() => toast('已复制', 'ok'));
  };
  const rm = el('button', null, '<svg viewBox="0 0 24 24" width="12" height="12" fill="none" stroke="currentColor" stroke-width="2"><path d="M18 6 6 18M6 6l12 12"/></svg>');
  rm.title = '忽略';
  rm.onclick = () => node.remove();
  ops.appendChild(cp);
  ops.appendChild(rm);
  node.appendChild(ops);

  return node;
}

/**
 * 「这是设计」：卡片说某处是 bug，但其实是我故意的。
 * 让用户写一句为什么，然后记进项目档案 —— 以后每次分析都会先读到它。
 * 不写也行，用标题兜一句，至少能阻止同一条再冒出来。
 */
function openDesignInput(node, c) {
  if (node.querySelector('.card-design')) return;
  const box = el('div', 'card-design');
  box.innerHTML = '<input type="text" placeholder="一句话说明：这个行为为什么是故意的？">'
    + '<div class="cd-ops">'
    + '<button class="btn btn-sm btn-primary" data-ok>记入档案</button>'
    + '<button class="btn btn-sm btn-ghost" data-cancel>取消</button></div>';
  node.appendChild(box);

  const input = box.querySelector('input');
  const okBtn = box.querySelector('[data-ok]');
  const cancelBtn = box.querySelector('[data-cancel]');
  input.focus();

  let busy = false;
  const submit = async () => {
    if (busy) return;
    busy = true;
    const text = input.value.trim()
      || `「${c.title || '该现象'}」属于我刻意为之的设计，不是 bug。`;
    const r = await api('/api/brief/rule', { text, title: c.title || '' });
    busy = false;
    if (!r.ok) { toast(r.error || '保存失败', 'bad'); return; }
    toast(`已记进项目档案（共 ${r.count} 条），以后不会再提`, 'ok');
    node.style.transition = 'opacity .28s';
    node.style.opacity = '0';
    setTimeout(() => node.remove(), 300);
    refreshState();
  };

  okBtn.onclick = submit;
  cancelBtn.onclick = () => box.remove();
  input.onkeydown = (e) => {
    if (e.key === 'Enter') { e.preventDefault(); e.stopPropagation(); submit(); }
    if (e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); box.remove(); }
  };
}

function shortPath(p) {
  const parts = String(p).replace(/\\/g, '/').split('/');
  const file = parts[parts.length - 1] || p;
  const dir = parts.length > 2 ? parts[parts.length - 2] + '/' : '';
  return dir + file;
}

/** 极简 markdown：只处理行内代码和 **加粗**，够用了 */
function mdLite(s) {
  return esc(s)
    .replace(/`([^`\n]+)`/g, '<code>$1</code>')
    .replace(/\*\*([^*\n]+)\*\*/g, '<strong>$1</strong>');
}

async function reveal(file, line) {
  const r = await api('/api/reveal', { path: file, line });
  if (!r.ok) toast(r.error || '打不开', 'bad');
}

/* ---------------------------------------------------------------- 事件 */

async function pollEvents() {
  try {
    const r = await api(`/api/events?since=${lastEventSeq}`);
    for (const ev of r.events || []) {
      lastEventSeq = Math.max(lastEventSeq, ev.seq);
      handleEvent(ev);
    }
    if (r.running && !analyzing) {
      $('btnCheck').textContent = '自动分析中…';
    }
  } catch { /* ignore */ }
  setTimeout(pollEvents, 1800);
}

function handleEvent(ev) {
  if (ev.kind === 'trigger') {
    /* 触发信号本身不打扰用户 */
  } else if (ev.kind === 'suggestions') {
    // 后台自己发现的：先说明是哪个动作触发的，再挂卡片
    addOriginTag(ev.reason, ev.label, Date.now() / 1000);
    if (ev.cards?.length) addCards(ev.cards);
    toast(`检测到${ev.label || '变化'}，${ev.count} 条建议`, 'ok');
  } else if (ev.kind === 'error') {
    toast(ev.message || '分析失败', 'bad');
  } else if (ev.kind === 'bridge_installed') {
    toast('桥接脚本已写入，等 Unity 编译完状态灯会变绿', 'ok');
  } else if (ev.kind === 'unity_launch') {
    toast('Unity 正在启动，等它加载完项目', 'ok');
  }
}

/* ---------------------------------------------------------------- 引导 */

let onbCheckedPath = '';

function maybeOnboard(s) {
  const onboarded = s.config?.onboarded;
  const needProj = !s.project;
  const needKey = !s.config?.ai?.has_key;

  if (!onboarded) {
    $('onboard').classList.remove('hide');
    $('onbStep1').style.opacity = needProj ? '1' : '.4';
    $('onbStep2').style.opacity = needKey ? '1' : '.4';
  } else {
    $('onboard').classList.add('hide');
  }

  // 缺 key 时用一条常驻提示，而不是每次启动都糊一层全屏引导
  const banner = $('setupBanner');
  if (needKey) {
    banner.classList.add('on');
    $('sbText').textContent = s.project
      ? '还没配置模型 Key —— 我现在只能截屏，不能给建议'
      : '还没配置模型 Key 和项目';
  } else if (needProj) {
    banner.classList.add('on');
    $('sbText').textContent = '还没选择 Unity 项目';
    $('btnGoSettings').textContent = '去选择';
  } else {
    banner.classList.remove('on');
  }
}

async function onbCheckPath() {
  const path = $('onbPath').value.trim();
  if (!path) { $('onbProjHint').textContent = '先填一个路径'; return; }
  const hint = $('onbProjHint');
  hint.className = 'onb-hint';
  hint.textContent = '检查中…';
  const r = await api('/api/project/choose', { path });
  if (!r.ok) {
    hint.className = 'onb-hint bad';
    hint.textContent = r.error || '这个路径不对';
    onbCheckedPath = '';
    return;
  }
  onbCheckedPath = path;
  const p = r.project;
  hint.className = 'onb-hint good';
  hint.textContent = `✓ ${p.name}　Unity ${p.version || '?'}`
    + `　${p.version_match ? '编辑器已匹配' : '编辑器版本不一致，可能提示升级'}`;
  await refreshState();
}

async function onbStart() {
  const path = $('onbPath').value.trim();
  const key = $('onbKey').value.trim();
  if (path && onbCheckedPath !== path) await onbCheckPath();
  if (!STATE?.project && !onbCheckedPath) {
    toast('先选一个有效的 Unity 项目', 'bad');
    return;
  }
  if (!key && !STATE?.config?.ai?.has_key) {
    toast('先填 API Key，否则没法分析', 'bad');
    return;
  }
  const patch = { onboarded: true };
  if (key) patch.ai = { api_key: key };
  await api('/api/config', { config: patch });
  $('onboard').classList.add('hide');
  await refreshState();
  toast('开始观察。你正常写代码就行', 'ok');
}

async function onbSkip() {
  await api('/api/config', { config: { onboarded: true } });
  $('onboard').classList.add('hide');
  await refreshState();
}

/* ---------------------------------------------------------------- 设置 */

function openDrawer() {
  const s = STATE;
  if (s) {
    const c = s.config || {};
    const a = c.ai || {};
    $('cfgBase').value = a.base_url || '';
    $('cfgKey').value = '';
    $('cfgKey').placeholder = a.has_key ? `已保存 ${a.key_tail}` : 'sk-...';
    $('cfgModel').value = a.model || '';
    $('cfgVision').value = a.vision_model || '';
    $('cfgInterval').value = c.capture?.interval_s ?? 30;
    $('intervalVal').textContent = (c.capture?.interval_s ?? 30) === 0
      ? '关闭' : `${c.capture?.interval_s ?? 30} 秒`;
    $('trgAuto').checked = !!c.triggers?.auto;
    $('trgScript').checked = !!c.triggers?.on_script_save;
    $('trgPlay').checked = !!c.triggers?.on_play_start;
    $('trgError').checked = !!c.triggers?.on_compile_error;
    $('cfgProject').value = c.project || '';
    $('cfgEditor').value = c.editor_exe || '';
    $('cfgAutoLaunch').checked = c.auto_launch_unity !== false;
  }
  $('mask').classList.add('on');
  $('drawer').classList.add('on');
  loadBrief();
}

/* ---------------------------------------------------------------- 项目认知 */

let BRIEF = { intro: '', rules: [], path: '' };

async function loadBrief() {
  const r = await api('/api/brief');
  if (!r.ok) {
    $('briefPath').textContent = r.error || '读不到项目档案';
    return;
  }
  BRIEF = { intro: r.intro || '', rules: r.rules || [], path: r.path || '' };
  $('cfgBriefIntro').value = BRIEF.intro;
  $('briefPath').textContent = BRIEF.path
    ? `存在 ${BRIEF.path}，也可以直接用记事本改` : '';
  renderBriefRules();
}

function renderBriefRules() {
  const box = $('briefRules');
  box.innerHTML = '';
  if (!BRIEF.rules.length) {
    box.innerHTML = '<p class="brief-empty">还没有记录。发现它把你故意的做法当 bug 时，'
      + '点卡片上的「这是设计」就会记到这里。</p>';
    return;
  }
  BRIEF.rules.forEach((r, i) => {
    const row = el('div', 'brief-rule');
    row.appendChild(el('span', null, esc(r.text)));
    const x = el('button', 'brief-x', '×');
    x.title = '删掉这条';
    x.onclick = async () => {
      const res = await api('/api/brief/rule/delete', { index: i });
      if (!res.ok) { toast(res.error || '删除失败', 'bad'); return; }
      BRIEF.rules = res.rules || [];
      renderBriefRules();
    };
    row.appendChild(x);
    box.appendChild(row);
  });
}

async function addBriefRule() {
  const input = $('newRule');
  const text = input.value.trim();
  if (!text) { input.focus(); return; }
  const r = await api('/api/brief/rule', { text });
  if (!r.ok) { toast(r.error || '保存失败', 'bad'); return; }
  input.value = '';
  BRIEF.rules = r.rules || [];
  renderBriefRules();
  toast(`已加入项目认知（共 ${r.count} 条）`, 'ok');
}

async function saveBrief() {
  const r = await api('/api/brief', {
    intro: $('cfgBriefIntro').value,
    rules: BRIEF.rules,
  });
  if (!r.ok) { toast(r.error || '保存失败', 'bad'); return; }
  toast('项目认知已保存，下次分析就会用上', 'ok');
  refreshState();
}

function closeDrawer() {
  $('mask').classList.remove('on');
  $('drawer').classList.remove('on');
}

async function saveConfig() {
  const ai = {
    base_url: $('cfgBase').value.trim() || 'https://api.deepseek.com',
    model: $('cfgModel').value.trim() || 'deepseek-flash',
    vision_model: $('cfgVision').value.trim(),
  };
  const k = $('cfgKey').value.trim();
  if (k) ai.api_key = k;

  const cfg = {
    ai,
    capture: { interval_s: Number($('cfgInterval').value) },
    triggers: {
      auto: $('trgAuto').checked,
      on_script_save: $('trgScript').checked,
      on_play_start: $('trgPlay').checked,
      on_compile_error: $('trgError').checked,
    },
    editor_exe: $('cfgEditor').value.trim(),
    auto_launch_unity: $('cfgAutoLaunch').checked,
  };

  const projPath = $('cfgProject').value.trim();
  if (projPath && projPath !== STATE?.config?.project) {
    const r = await api('/api/project/choose', { path: projPath });
    if (!r.ok) { toast(r.error || '项目路径不对', 'bad'); return; }
  }

  const r = await api('/api/config', { config: cfg });
  if (!r.ok) { toast(r.error || '保存失败', 'bad'); return; }
  toast('已保存', 'ok');
  await refreshState();
  closeDrawer();
}

async function testAI() {
  const box = $('testResult');
  box.className = 'test-result';
  box.textContent = '测试中…';
  const r = await api('/api/models');
  if (r.ok) {
    box.className = 'test-result ok';
    box.textContent = `连接正常，可用模型 ${r.models.length} 个`;
    const dl = $('modelList');
    dl.innerHTML = r.models.map((m) => `<option value="${esc(m)}">`).join('');
  } else {
    box.className = 'test-result bad';
    box.textContent = r.error || '连接失败';
  }
}

/* ---------------------------------------------------------------- 绑定 */

function bind() {
  $('btnCheck').onclick = () => analyze({ reason: 'manual' });
  $('btnFirstCheck').onclick = () => analyze({ reason: 'manual' });
  $('btnSend').onclick = sendFromComposer;
  $('question').onkeydown = (e) => {
    if (e.key === 'Enter' && !e.shiftKey) { e.preventDefault(); sendFromComposer(); }
  };

  $('btnSettings').onclick = openDrawer;
  $('btnCloseDrawer').onclick = closeDrawer;
  $('mask').onclick = closeDrawer;
  $('btnSaveCfg').onclick = saveConfig;
  $('btnTestAI').onclick = testAI;
  $('btnFetchModels').onclick = testAI;

  $('btnSaveBrief').onclick = saveBrief;
  $('btnAddRule').onclick = addBriefRule;
  $('newRule').onkeydown = (e) => {
    if (e.key === 'Enter') { e.preventDefault(); addBriefRule(); }
  };

  $('btnPause').onclick = () => {
    paused = !paused;
    $('btnPause').classList.toggle('active', paused);
    $('btnPause').title = paused ? '继续观察' : '暂停观察';
    if (paused) toast('已暂停截图。点左上角按钮恢复');
    else toast('继续观察');
  };

  $('cfgInterval').oninput = () => {
    const v = Number($('cfgInterval').value);
    $('intervalVal').textContent = v === 0 ? '关闭' : `${v} 秒`;
  };

  document.querySelectorAll('input[name=capmode]').forEach((r) => {
    r.onchange = async () => {
      await api('/api/config', { config: { capture: { mode: r.value } } });
      await refreshState();
      loadPreview();
    };
  });

  $('btnShotFull').onclick = () => {
    document.querySelector('input[name=capmode][value=fullscreen]').checked = true;
    document.querySelector('input[name=capmode][value=fullscreen]')
      .dispatchEvent(new Event('change'));
  };

  $('btnProj').onclick = () => {
    if (STATE?.project) api('/api/open-folder', {}).then(() => { });
    else openDrawer();
  };

  $('btnInstallBridge').onclick = async () => {
    const r = await api('/api/install-bridge', {});
    toast(r.ok ? '桥接脚本已写入 Assets/Editor' : (r.error || '失败'), r.ok ? 'ok' : 'bad');
  };

  $('btnOpenProject').onclick = async () => {
    const r = await api('/api/open-folder', {});
    if (!r.ok) toast(r.error || '打不开', 'bad');
  };

  // Unity 被最小化后窗口跑到屏幕外，状态灯是绿的但人看不到窗口
  $('btnFocusUnity').onclick = async () => {
    const r = await api('/api/unity/focus', {});
    if (!r.ok) return toast(r.error || '找不到 Unity 窗口', 'bad');
    toast(r.was_minimized ? '已把 Unity 窗口还原' : '已切到 Unity 窗口', 'ok');
    loadPreview();
  };

  // 跑完测试后场景常常停在空的"无标题"上，这个按钮把场景重新打开
  $('btnOpenScene').onclick = async () => {
    const r = await api('/api/scene/open', {});
    if (!r.ok) return toast(r.error || '打不开场景', 'bad');
    toast(`正在打开 ${r.name}…`, 'ok');
    setTimeout(loadPreview, 2500);
  };

  $('onbBrowse').onclick = onbCheckPath;
  $('onbSkip').onclick = onbSkip;
  $('onbPath').onkeydown = (e) => { if (e.key === 'Enter') onbCheckPath(); };
  $('onbKey').onkeydown = (e) => { if (e.key === 'Enter') onbStart(); };
  $('onbStart').onclick = onbStart;
  $('btnGoSettings').onclick = openDrawer;

  $('preview').onclick = () => {
    if (!$('preview').src) return;
    $('lbImg').src = $('preview').src;
    $('lightbox').classList.add('on');
  };
  $('lightbox').onclick = () => $('lightbox').classList.remove('on');
  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') {
      $('lightbox').classList.remove('on');
      closeDrawer();
    }
  });
}

function sendFromComposer() {
  const q = $('question').value.trim();
  $('question').value = '';
  // 点"发送"按钮会让输入框失焦，回来站着才能接着问下一句
  $('question').focus();
  analyze({ question: q, reason: 'manual' });
}

async function init() {
  bind();
  await refreshState();
  schedulePreview();
  pollEvents();

  // 直接带 #code 进来就进编辑器，方便收藏/刷新后停在原处
  if (location.hash === '#code') openCoder();
  // ?file=Assets/xxx.cs 直接打开指定脚本（给外部链接用）
  const wantFile = new URLSearchParams(location.search).get('file');
  if (wantFile) { openCoder(); openFile(wantFile); }

  // 有历史就铺出来
  const h = await api('/api/history');
  if (h.ok && h.items?.length) {
    renderHistory(h.items.slice(-8));
    // 打开就停在最新一条：既然是对话，往下看才是"接着聊"
    const f = $('feed');
    f.scrollTop = f.scrollHeight;
  }
}

/**
 * 把历史还原成一段对话。
 *
 * 老数据只存了卡片、没存提问（那时候根本没记 question），所以 question
 * 为空就只铺卡片。同一个问题在不同轮次会被反复提出来，而内存去重缓存
 * 重启就没了 —— 这里按标题+正文首行做指纹，只保留最后一次出现的位置。
 */
function renderHistory(items) {
  const flat = [];
  let lastReason = null;
  for (const it of items) {
    if (it.question) {
      flat.push({ t: 'me', text: it.question, ts: it.ts });
      lastReason = null;
    } else if (it.reason && it.reason !== 'question' && it.reason !== lastReason) {
      // 自己触发的那种，得交代一句是为什么冒出来的；连着同一原因不重复念。
      // reason=question 却没有 question 是早期版本留下的记录，那时没存提问内容，
      // 标一个空的「你的提问」只会让人困惑。
      flat.push({ t: 'tag', ts: it.ts, reason: it.reason, label: it.label });
      lastReason = it.reason;
    }
    if (it.cards?.length) {
      flat.push({
        t: 'cards', cards: it.cards.slice(), ts: it.ts,
        meta: it.meta, reason: it.reason, label: it.label,
      });
    } else if (it.text) {
      flat.push({ t: 'text', text: it.text, ts: it.ts });
    }
  }

  // 倒着扫：同一张卡片只留最后一次，前面重复的挖掉
  const seen = new Set();
  for (let i = flat.length - 1; i >= 0; i--) {
    const e = flat[i];
    if (e.t !== 'cards') continue;
    const kept = [];
    for (let k = e.cards.length - 1; k >= 0; k--) {
      const c = e.cards[k];
      const fp = `${c.title || ''}|${String(c.body || '').slice(0, 120)}`;
      if (seen.has(fp)) continue;
      seen.add(fp);
      kept.unshift(c);
    }
    e.cards = kept;
    if (!kept.length) e.t = 'skip';
  }

  let painted = 0;
  for (const e of flat) {
    if (e.t === 'me') {
      addUserMsg(e.text, e.ts);
      painted++;
    } else if (e.t === 'tag') {
      addOriginTag(e.reason, e.label, e.ts);
    } else if (e.t === 'text') {
      const g = el('div', 'msg-ai');
      g.appendChild(renderAnswer(e.text));
      addAiGroup(g, e.ts);
      painted++;
    } else if (e.t === 'cards') {
      const g = el('div', 'msg-ai');
      for (const c of e.cards) {
        g.appendChild(renderCard({ ...c, meta: e.meta }));
        feedItems.push(c);
        painted++;
      }
      addAiGroup(g, e.ts);
    }
  }

  if (painted) {
    $('feedEmpty')?.classList.add('hide');
    $('feedCount').textContent = feedItems.length ? String(feedItems.length) : '';
  }
}

/* ---------------------------------------------------------------- 代码编辑 */

const CODER = { open: false, files: [], path: '', baseMtime: 0, dirty: false, encoding: 'utf-8', aiUndo: null };

function coderDirty(v) {
  CODER.dirty = v;
  $('coderDirty').hidden = !v;
}

function renderGutter() {
  const ta = $('codeArea');
  const n = ta.value.split('\n').length;
  let s = '';
  for (let i = 1; i <= n; i++) s += i + '\n';
  const g = $('gutter');
  g.textContent = s;
  g.scrollTop = ta.scrollTop;
}

function updateCodePos() {
  const ta = $('codeArea');
  const upto = ta.value.slice(0, ta.selectionStart);
  const line = upto.split('\n').length;
  const col = upto.length - upto.lastIndexOf('\n');
  $('codePos').textContent = `行 ${line}，列 ${col}`;
}

function renderTree() {
  const q = $('fileFilter').value.trim().toLowerCase();
  const list = CODER.files.filter((f) => !q || f.path.toLowerCase().includes(q));
  const box = $('treeList');
  box.innerHTML = '';

  if (!list.length) {
    box.appendChild(el('div', 'tree-dir',
      q ? '没有匹配的文件' : 'Assets 下没有可编辑的脚本'));
    return;
  }

  // 按目录分组，同组内保持后端给的"最近修改优先"顺序
  const groups = new Map();
  for (const f of list) {
    const d = (!f.dir || f.dir === '.') ? 'Assets' : 'Assets/' + f.dir;
    if (!groups.has(d)) groups.set(d, []);
    groups.get(d).push(f);
  }

  for (const [dir, items] of groups) {
    box.appendChild(el('div', 'tree-dir', esc(dir)));
    for (const f of items) {
      const b = el('button', 'tree-item' + (f.path === CODER.path ? ' on' : ''));
      b.innerHTML = '<span class="fi"></span>' + esc(f.name);
      b.title = f.path;
      b.onclick = () => openFile(f.path);
      box.appendChild(b);
    }
  }
}

async function loadFiles() {
  const r = await api('/api/files');
  if (!r.ok) {
    CODER.files = [];
    $('treeList').innerHTML = '';
    $('treeList').appendChild(el('div', 'tree-dir', esc(r.error || '拉不到文件列表')));
    return;
  }
  CODER.files = r.files || [];
  renderTree();
}

function scaffoldFor(rel) {
  if (!/\.cs$/i.test(rel)) return '';
  const cls = (rel.split('/').pop() || 'NewScript').replace(/\.[^.]+$/, '');
  return `using UnityEngine;\n\npublic class ${cls} : MonoBehaviour\n{\n`
    + '    void Start()\n    {\n    }\n\n    void Update()\n    {\n    }\n}\n';
}

async function openFile(path) {
  if (CODER.dirty && !confirm('当前文件的改动还没保存，切走就丢了。继续？')) return;

  const r = await api('/api/file?path=' + encodeURIComponent(path));
  if (!r.ok) return toast(r.error || '打不开这个文件', 'bad');

  const ta = $('codeArea');
  const isNew = r.exists === false;

  CODER.path = r.path;
  CODER.baseMtime = r.mtime || 0;
  CODER.encoding = r.encoding || 'utf-8';   // 按原编码写回，别把 GBK 文件转成 UTF-8
  // 换文件必须清掉撤销快照：否则在 B 文件点「撤销 AI 改动」
  // 会把 A 文件的旧内容整段贴进来。
  CODER.aiUndo = null;
  $('btnUndoAi').hidden = true;
  if (AIE.open) closeAiEdit();
  ta.value = isNew ? scaffoldFor(r.path) : (r.text || '');

  $('coderPath').textContent = r.path;
  $('coderPath').classList.add('active');
  $('codeEmpty').hidden = true;
  coderDirty(isNew);

  renderGutter();
  updateCodePos();
  renderTree();

  $('codeInfo').textContent = isNew
    ? '新文件 · 保存后创建'
    : `${r.text.length} 字符 · ${r.text.split('\n').length} 行`;

  ta.focus();
  ta.setSelectionRange(0, 0);
  ta.scrollTop = 0;
}

async function saveFile() {
  if (!CODER.path) return toast('先在左边打开一个文件', 'bad');

  const r = await api('/api/file/save', {
    path: CODER.path,
    text: $('codeArea').value,
    base_mtime: CODER.baseMtime,
    encoding: CODER.encoding,
  });

  if (!r.ok) {
    if (r.conflict) {
      if (confirm(r.error + '\n\n要用你现在的版本覆盖吗？')) {
        CODER.baseMtime = 0;      // 0 = 跳过冲突检查
        return saveFile();
      }
      return;
    }
    return toast(r.error || '保存失败', 'bad');
  }

  CODER.baseMtime = r.mtime;
  coderDirty(false);
  $('codeInfo').textContent =
    `${r.bytes} 字节 · 已保存 ${new Date().toLocaleTimeString('zh-CN', { hour12: false })}`;
  toast(r.created ? `已创建 ${r.path.split('/').pop()}`
                  : '已保存，Unity 正在重新编译', 'ok');
  loadFiles();                     // 新文件要出现在列表里
}

async function newFile() {
  const raw = prompt('新建脚本，路径相对 Assets（例：Scripts/PlayerDash.cs）');
  if (!raw || !raw.trim()) return;
  let rel = raw.trim().replace(/\\/g, '/').replace(/^\/+/, '');
  if (rel.startsWith('Assets/')) rel = rel.slice(7);
  if (!/\.[A-Za-z0-9]+$/.test(rel)) rel += '.cs';
  openFile('Assets/' + rel);
}

/* ---------------------------------------------------------------- AI 改写 */

const AIE = {
  open: false, start: 0, end: 0, whole: false,
  code: '', busy: false, instruction: '',
};

/** 统一的 SSE 请求：按空行切事件，遇到 error 事件直接抛 */
async function ssePost(url, payload, onEvent) {
  const res = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload),
  });
  if (!res.ok) {
    const j = await res.json().catch(() => ({}));
    throw new Error(j.error || `HTTP ${res.status}`);
  }
  const reader = res.body.getReader();
  const dec = new TextDecoder();
  let buf = '';
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    buf += dec.decode(value, { stream: true });
    let idx;
    while ((idx = buf.indexOf('\n\n')) >= 0) {
      const raw = buf.slice(0, idx);
      buf = buf.slice(idx + 2);
      let ev = 'message';
      let data = '';
      for (const line of raw.split('\n')) {
        if (line.startsWith('event:')) ev = line.slice(6).trim();
        else if (line.startsWith('data:')) data += line.slice(5).trim();
      }
      if (!data) continue;
      let j = {};
      try { j = JSON.parse(data); } catch { continue; }
      if (ev === 'error') throw new Error(j.message || '请求失败');
      onEvent(ev, j);
    }
  }
}

/** 行级 LCS。返回 [{t:' '|'-'|'+', s}] */
function lcsDiff(a, b) {
  const n = a.length;
  const m = b.length;
  const dp = Array.from({ length: n + 1 }, () => new Uint16Array(m + 1));
  for (let i = n - 1; i >= 0; i--) {
    for (let j = m - 1; j >= 0; j--) {
      dp[i][j] = a[i] === b[j]
        ? dp[i + 1][j + 1] + 1
        : Math.max(dp[i + 1][j], dp[i][j + 1]);
    }
  }
  const out = [];
  let i = 0;
  let j = 0;
  while (i < n && j < m) {
    if (a[i] === b[j]) { out.push({ t: ' ', s: a[i] }); i++; j++; }
    else if (dp[i + 1][j] >= dp[i][j + 1]) { out.push({ t: '-', s: a[i] }); i++; }
    else { out.push({ t: '+', s: b[j] }); j++; }
  }
  while (i < n) out.push({ t: '-', s: a[i++] });
  while (j < m) out.push({ t: '+', s: b[j++] });
  return out;
}

/**
 * 算出行级差异并裁掉无关的上下文。
 * 先在两端掐掉完全相同的行，只对中间做 LCS —— 改一行的方法时，
 * 整文件 800 行里有 790 行是前后缀，不掐掉的话 DP 表会白算一遍。
 */
function buildDiff(oldText, newText, ctx = 3) {
  const a = oldText.split('\n');
  const b = newText.split('\n');
  let p = 0;
  while (p < a.length && p < b.length && a[p] === b[p]) p++;
  let s = 0;
  while (s < a.length - p && s < b.length - p
         && a[a.length - 1 - s] === b[b.length - 1 - s]) s++;

  const aMid = a.slice(p, a.length - s);
  const bMid = b.slice(p, b.length - s);
  let mid;
  if (aMid.length * bMid.length > 400000) {
    // 太大：放弃对齐，直接"删光再插入"，至少不会把浏览器卡死
    mid = aMid.map((l) => ({ t: '-', s: l }))
      .concat(bMid.map((l) => ({ t: '+', s: l })));
  } else {
    mid = lcsDiff(aMid, bMid);
  }

  const rows = [];
  let oldNo = 1;
  let newNo = 1;
  const push = (t, str, o, n2) => rows.push({ t, s: str, o, n: n2 });
  a.slice(0, p).forEach((l) => { push(' ', l, oldNo++, newNo++); });
  mid.forEach((x) => {
    if (x.t === ' ') push(' ', x.s, oldNo++, newNo++);
    else if (x.t === '-') push('-', x.s, oldNo++, null);
    else push('+', x.s, null, newNo++);
  });
  a.slice(a.length - s).forEach((l) => { push(' ', l, oldNo++, newNo++); });

  // 只保留改动附近的 ctx 行，其余折叠
  const keep = new Array(rows.length).fill(false);
  rows.forEach((r, i) => {
    if (r.t === ' ') return;
    for (let k = Math.max(0, i - ctx); k <= Math.min(rows.length - 1, i + ctx); k++) keep[k] = true;
  });
  const out = [];
  let hidden = 0;
  rows.forEach((r, i) => {
    if (keep[i]) {
      if (hidden) { out.push({ t: 'gap', hidden }); hidden = 0; }
      out.push(r);
    } else {
      hidden++;
    }
  });
  if (hidden) out.push({ t: 'gap', hidden });
  return out;
}

function renderDiff(rows) {
  const box = $('aeDiff');
  box.innerHTML = '';
  const frag = document.createDocumentFragment();
  rows.forEach((r) => {
    if (r.t === 'gap') {
      const g = el('div', 'dl gap');
      g.textContent = `⋯⋯  ${r.hidden} 行没动  ⋯⋯`;
      frag.appendChild(g);
      return;
    }
    const line = el('div', 'dl' + (r.t === '+' ? ' add' : r.t === '-' ? ' del' : ''));
    const no = el('span', 'n');
    no.textContent = r.t === '+' ? (r.n ?? '') : (r.o ?? '');
    const mark = el('span', 'mark');
    mark.textContent = r.t === ' ' ? '' : r.t;
    const code = el('span');
    code.textContent = r.s === '' ? ' ' : r.s;
    line.append(no, mark, code);
    frag.appendChild(line);
  });
  box.appendChild(frag);
  box.scrollTop = 0;
}

function aiScopeLabel() {
  const ta = $('codeArea');
  const sel = ta.value.slice(AIE.start, AIE.end);
  const chip = $('aeScope');
  if (AIE.whole) {
    chip.classList.add('whole');
    chip.textContent = `整个文件 · ${ta.value.split('\n').length} 行`;
  } else {
    chip.classList.remove('whole');
    const lines = sel.split('\n').length;
    const from = ta.value.slice(0, AIE.start).split('\n').length;
    chip.textContent = `第 ${from} 行起 · ${lines} 行`;
  }
}

function openAiEdit() {
  if (!CODER.path) return toast('先在左边打开一个文件', 'bad');
  if (!STATE?.config?.ai?.has_key) return toast('还没填 API Key，点右上角齿轮', 'bad');

  const ta = $('codeArea');
  AIE.start = ta.selectionStart;
  AIE.end = ta.selectionEnd;
  AIE.whole = AIE.start === ta.selectionEnd;
  AIE.code = '';
  $('aiEdit').hidden = false;
  AIE.open = true;
  $('aeResult').hidden = true;
  $('aeDiff').innerHTML = '';
  aiScopeLabel();
  $('aeInput').value = '';
  $('aeInput').focus();
}

function closeAiEdit() {
  $('aiEdit').hidden = true;
  AIE.open = false;
  $('codeArea').focus();
}

async function runAiEdit() {
  if (AIE.busy) return;
  const instruction = $('aeInput').value.trim();
  if (!instruction) {
    $('aeInput').focus();
    return toast('先说一句要它怎么改', 'bad');
  }
  const ta = $('codeArea');

  AIE.busy = true;
  AIE.instruction = instruction;
  $('aeRun').disabled = true;
  $('aeRun').textContent = '生成中…';
  $('aeApply').disabled = true;
  $('aeResult').hidden = false;
  $('aeMeta').textContent = '正在发给模型…';

  const diffBox = $('aeDiff');
  diffBox.innerHTML = '';
  const pre = el('pre', 'ae-raw');
  diffBox.appendChild(pre);

  const t0 = Date.now();
  try {
    let acc = '';
    let done = null;
    await ssePost('/api/ai/edit', {
      path: CODER.path,
      text: ta.value,
      start: AIE.start,
      end: AIE.end,
      whole: AIE.whole,
      instruction,
    }, (ev, j) => {
      if (ev === 'start') {
        $('aeMeta').textContent =
          `正在改 ${j.lines} 行（${j.level === 'high' ? '深度思考' : '快速'}）…`;
      } else if (ev === 'think') {
        $('aeMeta').textContent = `正在想…（已推理 ${j.chars || 0} 字）`;
      } else if (ev === 'delta') {
        acc += j.text || '';
        pre.textContent = acc;
        diffBox.scrollTop = diffBox.scrollHeight;
      } else if (ev === 'done') {
        done = j;
      }
    });

    if (!done) throw new Error('连接中断，没收到结果');

    if (!done.ok) {
      diffBox.innerHTML = '';
      const note = el('div', 'ae-note warn');
      note.textContent = done.message || '模型这次没给出可直接用的代码';
      diffBox.appendChild(note);
      $('aeMeta').textContent = costLine(done.meta) || '';
      return;
    }

    AIE.code = done.code;
    AIE.start = done.start;
    AIE.end = done.end;
    AIE.whole = done.whole;

    const oldText = AIE.whole ? ta.value : ta.value.slice(AIE.start, AIE.end);
    const rows = buildDiff(oldText, AIE.code);
    renderDiff(rows);

    if (done.truncated) {
      const note = el('div', 'ae-note warn',
        '输出被长度上限截断了，这段代码可能不完整 —— 建议选小一点的范围再试。');
      diffBox.prepend(note);
    }

    const added = rows.filter((r) => r.t === '+').length;
    const removed = rows.filter((r) => r.t === '-').length;
    $('aeMeta').textContent =
      `+${added} −${removed} 行 · ${costLine(done.meta)} · ${((Date.now() - t0) / 1000).toFixed(0)}s`;
    $('aeApply').disabled = false;
  } catch (e) {
    diffBox.innerHTML = '';
    const note = el('div', 'ae-note bad');
    note.textContent = e.message || String(e);
    diffBox.appendChild(note);
    $('aeMeta').textContent = '';
  } finally {
    AIE.busy = false;
    $('aeRun').disabled = false;
    $('aeRun').textContent = '生成';
  }
}

function applyAiEdit() {
  if (!AIE.code) return;
  const ta = $('codeArea');
  const snapshot = { text: ta.value, start: AIE.start, end: AIE.end };

  let code = AIE.code;
  if (!AIE.whole) {
    // 尾换行对齐，否则每应用一次就多/少一个空行，Ctrl+Z 都救不回来
    const sel = snapshot.text.slice(AIE.start, AIE.end);
    const selNl = sel.endsWith('\n');
    const codeNl = code.endsWith('\n');
    if (selNl && !codeNl) code += '\n';
    if (!selNl && codeNl) code = code.replace(/\n+$/, '');
    ta.value = snapshot.text.slice(0, AIE.start) + code + snapshot.text.slice(AIE.end);
    const caret = AIE.start + code.length;
    ta.setSelectionRange(AIE.start, caret);
  } else {
    ta.value = code;
    ta.setSelectionRange(0, 0);
  }

  CODER.aiUndo = snapshot;
  $('btnUndoAi').hidden = false;
  coderDirty(true);
  renderGutter();
  updateCodePos();
  closeAiEdit();
  toast('已应用，看一眼没问题就 Ctrl+S 保存', 'ok');
}

function undoAiEdit() {
  if (!CODER.aiUndo) return;
  const ta = $('codeArea');
  ta.value = CODER.aiUndo.text;
  ta.setSelectionRange(CODER.aiUndo.start, CODER.aiUndo.end);
  CODER.aiUndo = null;
  $('btnUndoAi').hidden = true;
  coderDirty(true);
  renderGutter();
  updateCodePos();
  toast('已还原到 AI 改之前', 'ok');
}

function openCoder() {
  $('coder').hidden = false;
  CODER.open = true;
  if (location.hash !== '#code') history.replaceState(null, '', '#code');
  if (!STATE?.project) toast('还没选项目，先在设置里选一个 Unity 项目', 'bad');
  loadFiles().then(() => {
    if (!CODER.path) {
      $('codeEmpty').hidden = false;
      $('codeInfo').textContent = '—';
    }
  });
}

function closeCoder() {
  if (CODER.dirty && !confirm('有改动还没保存，确定关掉？')) return;
  $('coder').hidden = true;
  CODER.open = false;
  if (location.hash === '#code') history.replaceState(null, '', location.pathname);
}

function bindCoder() {
  $('btnCode').onclick = openCoder;
  $('btnCloseCoder').onclick = closeCoder;
  $('btnSaveFile').onclick = saveFile;
  $('btnNewFile').onclick = newFile;
  $('fileFilter').oninput = renderTree;

  $('btnAiEdit').onclick = openAiEdit;
  $('aeRun').onclick = runAiEdit;
  $('aeCancel').onclick = closeAiEdit;
  $('aeApply').onclick = applyAiEdit;
  $('aeRetry').onclick = runAiEdit;
  $('aeDiscard').onclick = () => { $('aeResult').hidden = true; $('aeInput').focus(); };
  $('btnUndoAi').onclick = undoAiEdit;

  // 输入框里 Ctrl+Enter 直接生成；结果出来后再按一次就是应用
  $('aeInput').addEventListener('keydown', (e) => {
    if (e.key === 'Enter' && (e.ctrlKey || e.metaKey)) { e.preventDefault(); runAiEdit(); }
    else if (e.key === 'Escape') { e.preventDefault(); closeAiEdit(); }
  });

  const ta = $('codeArea');
  ta.addEventListener('input', () => { coderDirty(true); renderGutter(); updateCodePos(); });
  ta.addEventListener('scroll', () => { $('gutter').scrollTop = ta.scrollTop; });
  ta.addEventListener('click', updateCodePos);
  ta.addEventListener('keyup', updateCodePos);

  ta.addEventListener('keydown', (e) => {
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') {
      e.preventDefault();
      openAiEdit();
      return;
    }
    if (e.key === 'Tab') {
      // 不用默认行为：它会跳出去，写代码没法用
      e.preventDefault();
      const s = ta.selectionStart;
      const en = ta.selectionEnd;
      ta.setRangeText('    ', s, en, 'end');
      ta.dispatchEvent(new Event('input'));
    }
  });

  document.addEventListener('keydown', (e) => {
    if (!CODER.open) return;
    if (AIE.open) {
      // 面板开着时，Ctrl+Enter 在哪儿按都算"生成/应用"
      if (e.key === 'Enter' && (e.ctrlKey || e.metaKey)) {
        e.preventDefault();
        if (!$('aeResult').hidden && !$('aeApply').disabled) applyAiEdit();
        else runAiEdit();
        return;
      }
      if (e.key === 'Escape') { e.preventDefault(); closeAiEdit(); return; }
    }
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 's') {
      // 焦点可能不在编辑框里（比如在筛选框），这里再兜一次
      e.preventDefault();
      saveFile();
    } else if ((e.ctrlKey || e.metaKey) && e.key === 'Escape') {
      closeCoder();
    }
  });
}

/* ---------------------------------------------------------------- 应用 */

// 打包后没有控制台，关窗口 ≠ 关进程，所以给一个明确的出口
function bindApp() {
  const quit = $('btnQuit');
  if (!quit) return;
  quit.onclick = async () => {
    if (!window.confirm('退出 Unity Copilot？\n\n本地服务会一起关闭，Unity 编辑器不受影响。')) return;
    quit.disabled = true;
    try { await api('/api/app/quit', {}); } catch (e) { /* 服务可能已经先退了 */ }
    document.body.innerHTML =
      '<div class="bye"><div class="bye-title">已退出</div>' +
      '<div class="bye-sub">服务已关闭，可以关掉这个窗口了。</div></div>';
    setTimeout(() => { try { window.close(); } catch (e) { /* 浏览器不允许就算了 */ } }, 500);
  };
}

bindCoder();
bindApp();

init();
