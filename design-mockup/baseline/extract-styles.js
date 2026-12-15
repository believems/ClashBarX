/* ClashBarX 原型样式提取器（视觉基线「表对表」原型侧数据源）
 *
 * 在 index.html 页面内运行，挂 window.__cbxExtract。把原型各面全部可见元素的计算样式
 * 导出为结构化 JSON：实现侧取证入口（环境变量 CLASHBARX_VISUAL_DUMP 触发的应用内离屏取证）
 * 输出同构数据，由比对工具按映射表逐元素比对。数值口径为 CSS 逻辑像素（与显示缩放无关）。
 *
 * 取数时机：切面后等 SETTLE_MS 再取——原型有页面进入动画（translateY 3px/150ms）与
 * padding 过渡（250ms），动画第一帧取到的位置比稳态偏 3px。
 *
 * 复现（一条命令，无需人工操作浏览器）：在本目录执行 node extract.mjs —— 自起静态服务、
 * 用 Playwright 缓存的 Chromium 无头加载 index.html、浅深各提取一遍，写出
 * prototype-styles.{light,dark}.json；随后执行 python3 -I render-tables.py 重生成标注表
 * （其中含「元素→样式组」对应关系的自检）。
 * 手工方式：任意静态服务打开 index.html → 控制台先加载本脚本，再
 * __cbxExtract.dump().then(s => copy(s)) 得当前主题的 JSON 字符串。
 */
(function () {
  'use strict';

  var SETTLE_MS = 450;
  var SKIP = { SCRIPT: 1, STYLE: 1, DEFS: 1, SYMBOL: 1, USE: 1, STOP: 1, LINEARGRADIENT: 1, RADIALGRADIENT: 1, CLIPPATH: 1, MASK: 1, TITLE: 1 };
  var SVG_SHAPES = { path: 1, circle: 1, ellipse: 1, rect: 1, line: 1, polyline: 1, polygon: 1 };

  var FONT = ['fontFamily', 'fontSize', 'fontWeight', 'fontStyle', 'lineHeight', 'letterSpacing', 'color'];
  var BOX = ['backgroundColor', 'backgroundImage', 'borderTopWidth', 'borderRightWidth', 'borderBottomWidth', 'borderLeftWidth',
    'borderTopStyle', 'borderRightStyle', 'borderBottomStyle', 'borderLeftStyle', 'borderTopColor', 'borderRightColor',
    'borderBottomColor', 'borderLeftColor', 'borderTopLeftRadius', 'borderTopRightRadius', 'borderBottomRightRadius',
    'borderBottomLeftRadius', 'boxShadow', 'opacity', 'fill', 'stroke', 'strokeWidth', 'strokeLinecap', 'strokeLinejoin',
    'outlineStyle', 'outlineWidth', 'outlineColor', 'backdropFilter', 'textDecorationLine', 'transform'];
  var LAYOUT = ['display', 'position', 'columnGap', 'rowGap', 'paddingTop', 'paddingRight', 'paddingBottom', 'paddingLeft',
    'marginTop', 'marginRight', 'marginBottom', 'marginLeft', 'alignItems', 'justifyContent', 'flexDirection', 'flexGrow',
    'flexShrink', 'flexBasis', 'alignSelf', 'textAlign', 'whiteSpace', 'overflowX', 'overflowY', 'zIndex', 'boxSizing'];

  // 后台/不可见页面里定时器会被大幅节流（Chromium 对隐藏较久的页面每分钟才触发一次），
  // 等待与调度一律用同步自旋 + MessageChannel 宏任务，不依赖 setTimeout。
  function spin(ms) { var t = performance.now(); while (performance.now() - t < ms) { /* 自旋等待 */ } }
  function macro(fn) {
    var mc = new MessageChannel();
    mc.port1.onmessage = function () { mc.port1.close(); fn(); };
    mc.port2.postMessage(0);
  }
  function pick(cs, props) {
    var o = {};
    for (var i = 0; i < props.length; i++) o[props[i]] = cs[props[i]];
    return o;
  }
  function r05(v) { return Math.round(v * 2) / 2; }
  function ownText(el) {
    var s = '';
    for (var i = 0; i < el.childNodes.length; i++) {
      if (el.childNodes[i].nodeType === 3) s += el.childNodes[i].nodeValue;
    }
    s = s.replace(/\s+/g, ' ').trim();
    return s.length > 48 ? s.slice(0, 48) + '…' : s;
  }
  function shown(el, cs) {
    if (cs.display === 'none' || cs.visibility === 'hidden' || parseFloat(cs.opacity) === 0) return false;
    var r = el.getBoundingClientRect();
    return r.width > 0 || r.height > 0;
  }
  function stateOf(el) {
    var s = [];
    ['aria-checked', 'aria-selected', 'aria-expanded', 'aria-disabled', 'aria-pressed', 'aria-valuenow'].forEach(function (a) {
      if (el.hasAttribute(a)) s.push(a.replace('aria-', '') + '=' + el.getAttribute(a));
    });
    if (el.disabled) s.push('disabled');
    if (el.checked) s.push('checked');
    if (el.classList.contains('open')) s.push('open');
    if (el.classList.contains('on')) s.push('on');
    if (el.classList.contains('active')) s.push('active');
    if (el.classList.contains('selected')) s.push('selected');
    return s.join(' ');
  }
  // 面内元素路径：tag.class[n]（同父同 tag 同 class 的第 n 个），供人工定位与映射表引用
  function pathOf(el, root) {
    var parts = [], cur = el;
    while (cur && cur !== root && cur.nodeType === 1) {
      var tag = cur.tagName.toLowerCase(), cls = cur.getAttribute('class');
      var name = tag + (cls ? '.' + cls.trim().split(/\s+/).join('.') : '');
      var sib = cur.parentElement ? cur.parentElement.children : [], idx = 0, seen = 0;
      for (var i = 0; i < sib.length; i++) {
        var s = sib[i], st = s.tagName.toLowerCase() + (s.getAttribute('class') ? '.' + s.getAttribute('class').trim().split(/\s+/).join('.') : '');
        if (st === name) { seen++; if (s === cur) idx = seen; }
      }
      parts.unshift(seen > 1 ? name + '[' + idx + ']' : name);
      cur = cur.parentElement;
    }
    return parts.join(' > ');
  }
  function inkBox(el, originRect) {
    var range = document.createRange(), x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9, any = false;
    for (var i = 0; i < el.childNodes.length; i++) {
      var n = el.childNodes[i];
      if (n.nodeType !== 3 || !n.nodeValue.trim()) continue;
      range.selectNodeContents(n);
      var rects = range.getClientRects();
      for (var j = 0; j < rects.length; j++) {
        var r = rects[j];
        if (!r.width || !r.height) continue;
        any = true;
        x0 = Math.min(x0, r.left); y0 = Math.min(y0, r.top); x1 = Math.max(x1, r.right); y1 = Math.max(y1, r.bottom);
      }
    }
    range.detach();
    return any ? [r05(x0 - originRect.left), r05(y0 - originRect.top), r05(x1 - x0), r05(y1 - y0)] : null;
  }

  // 作者样式表里对该元素生效、且确实决定了其尺寸的显式 width / height 声明（不含 min-/max-）。
  // 用来区分「设计定死的尺寸」与「由文本行盒撑出来的尺寸」：后者的盒高与纵坐标随平台字体与
  // 浏览器版本浮动（同一原型换一个 Chrome 版本即有近半数元素纵坐标相差 0.5~3.5px），跨机不可比。
  // 命中同一元素的几条规则里，取 px 字面量与计算尺寸吻合的那条（不重算特异度级联）。
  var sizeRules = null, varMap = null;
  function collectSizeRules(rules, media) {
    for (var i = 0; i < rules.length; i++) {
      var r = rules[i];
      if (r.type === 4) { collectSizeRules(r.cssRules, r.conditionText || (r.media && r.media.mediaText) || media); continue; }
      if (r.type !== 1 || !r.selectorText) continue;
      var w = r.style.getPropertyValue('width'), h = r.style.getPropertyValue('height');
      w = w && w !== 'auto' ? w : undefined; h = h && h !== 'auto' ? h : undefined;
      if (w || h) sizeRules.push({ sel: r.selectorText, media: media, w: w, h: h });
    }
  }
  function pxOf(v, cs) {
    if (!v) return null;
    var m = String(v).trim().match(/^-?[\d.]+px$/);
    if (m) return parseFloat(v);
    var k = String(v).trim().match(/^var\(\s*(--[\w-]+)/);
    if (!k) return null;
    // 先看元素自己身上的局部变量（如 .switch 的 --sw-w），再看主题令牌
    var local = cs && String(cs.getPropertyValue(k[1])).trim();
    if (local) return pxOf(local);
    return varMap && varMap[k[1]] ? pxOf(varMap[k[1]]) : null;
  }
  function explicitSize(el, cs) {
    if (!sizeRules) {
      sizeRules = []; varMap = cssVars();
      for (var s = 0; s < document.styleSheets.length; s++) {
        try { collectSizeRules(document.styleSheets[s].cssRules, null); } catch (e) { /* 跨域样式表读不到 */ }
      }
    }
    var out = {}, cand = { w: [], h: [] }, axis = { w: ['ew', cs.width], h: ['eh', cs.height] };
    if (cs.display === 'inline') return out; // 非替换行内元素：width / height 不生效
    for (var i = 0; i < sizeRules.length; i++) {
      var r = sizeRules[i];
      if (r.media && !window.matchMedia(r.media).matches) continue;
      try { if (!el.matches(r.sel)) continue; } catch (e) { continue; }
      if (r.w) cand.w.push(r.w);
      if (r.h) cand.h.push(r.h);
    }
    var iw = el.style.getPropertyValue('width'), ih = el.style.getPropertyValue('height'); // 内联声明（如日志表列宽）
    if (iw && iw !== 'auto') cand.w.push(iw);
    if (ih && ih !== 'auto') cand.h.push(ih);
    for (var a in axis) {
      // 注意 pick 每轮必须显式置空：var 声明不带初始化不会清掉上一轮的值
      var used = parseFloat(axis[a][1]), pick = null;
      for (var j = 0; j < cand[a].length; j++) {
        var px = pxOf(cand[a][j], cs);
        if (px === null ? j === cand[a].length - 1 : Math.abs(px - used) <= 0.51) pick = cand[a][j];
      }
        if (pick !== null) out['e' + a] = pxOf(pick, cs) !== null ? pxOf(pick, cs) + 'px' : pick;
    }
    return out;
  }

  // 提取一个面：root=面根；origin=坐标原点元素（主窗内各面统一以 #mainWin 为原点）
  function extract(key, rootSel, originSel) {
    var root = document.querySelector(rootSel), origin = document.querySelector(originSel);
    if (!root || !origin) return { key: key, error: 'not found: ' + (root ? originSel : rootSel) };
    var or = origin.getBoundingClientRect(), rr = root.getBoundingClientRect();
    var groups = [], gindex = {}, gpos = {}, elements = [], n = 0;
    var list = [root].concat([].slice.call(root.querySelectorAll('*')));
    for (var i = 0; i < list.length; i++) {
      var el = list[i];
      if (el.namespaceURI === 'http://www.w3.org/2000/svg' && !SVG_SHAPES[el.tagName.toLowerCase()]) continue;
      if (SKIP[el.tagName]) continue;
      var cs = getComputedStyle(el);
      if (!shown(el, cs)) continue;
      var r = el.getBoundingClientRect();
      var font = pick(cs, FONT), box = pick(cs, BOX), layout = pick(cs, LAYOUT);
      var cls = el.getAttribute('class') || '';
      var gkey = el.tagName + '|' + cls + '|' + JSON.stringify(font) + JSON.stringify(box) + JSON.stringify(layout);
      var g = gindex[gkey];
      if (!g) {
        g = { tag: el.tagName.toLowerCase(), classes: cls.split(/\s+/).filter(Boolean).join(' '), n: 0,
          sample: ownText(el), boxes: [], font: font, box: box, layout: layout };
        gindex[gkey] = g; gpos[gkey] = groups.length; groups.push(g);
      }
      g.n++;
      var b = [r05(r.left - or.left), r05(r.top - or.top), r05(r.width), r05(r.height)];
      var bs = g.boxes;
      if (bs.length < 400 && !bs.some(function (x) { return x[0] === b[0] && x[1] === b[1] && x[2] === b[2] && x[3] === b[3]; })) bs.push(b);
      var text = ownText(el);
      // g 必须是元素自己所属组的序号（gpos），不能用 groups.length - 1——后者是最近一次
      // 新建组的序号，同组第二个及之后的元素会串到别的组上。
      // ew / eh = 作者显式声明的宽 / 高（仅当有声明时出现；经 var() 引用的按元素解析成 px）；
      // 没有的元素其宽高由内容与布局撑出。
      elements.push(Object.assign({ g: gpos[gkey], p: pathOf(el, root), t: text || undefined, s: stateOf(el) || undefined,
        b: b, ink: text ? inkBox(el, or) : null }, explicitSize(el, cs)));
      n++;
    }
    return { key: key, selector: rootSel, origin: originSel,
      rootBox: [r05(rr.left - or.left), r05(rr.top - or.top), r05(rr.width), r05(rr.height)],
      // elements=逐实例明细（g=所属样式组序号, p=面内路径, t=自有文本, s=状态, b=[x,y,w,h], ink=字面盒）；groups=按样式聚合
      count: n, elements: elements, groups: groups };
  }

  function cssVars() {
    var cs = getComputedStyle(document.documentElement), vars = {}, i;
    for (i = 0; i < cs.length; i++) if (cs[i].indexOf('--') === 0) vars[cs[i]] = cs.getPropertyValue(cs[i]).trim();
    // 主题变量挂在 body[data-theme] 上
    var bs = getComputedStyle(document.body);
    for (i = 0; i < bs.length; i++) if (bs[i].indexOf('--') === 0) vars[bs[i]] = bs.getPropertyValue(bs[i]).trim();
    return vars;
  }
  // 样式表静态规则：交互态（:hover/:active/…）原型未在默认态渲染，靠规则文本对照。
  // 取作者书写的原始声明并保留简写形态：简写值含 var() 时，CSSStyleDeclaration 对展开后的
  // 长写属性取值为空，按属性名逐个读会得到大量空值（如 .btn:hover 的 background-image）。
  // 另附 resolved：把 var(--x) 按当前主题的令牌值替换后的结果，供比对直接使用。
  function splitTop(text, sep) {
    var out = [], cur = '', q = '', depth = 0;
    for (var i = 0; i < text.length; i++) {
      var ch = text[i];
      if (q) { cur += ch; if (ch === q && text[i - 1] !== '\\') q = ''; continue; }
      if (ch === '"' || ch === "'") { q = ch; cur += ch; continue; }
      if (ch === '(') depth++; else if (ch === ')') depth--;
      if (ch === sep && depth === 0) { out.push(cur); cur = ''; continue; }
      cur += ch;
    }
    if (cur.trim()) out.push(cur);
    return out;
  }
  function cssRules(vars) {
    var out = [];
    function resolve(v) {
      for (var n = 0; n < 12 && /var\(/.test(v); n++) {
        v = v.replace(/var\(\s*(--[\w-]+)\s*(?:,\s*([^()]*\s*(?:\([^()]*\)[^()]*)*))?\s*\)/g,
          function (m, k, fb) { return vars[k] !== undefined ? vars[k] : (fb !== undefined ? fb.trim() : m); });
      }
      return v.replace(/\s+/g, ' ').trim();
    }
    function walk(rules, media) {
      for (var i = 0; i < rules.length; i++) {
        var r = rules[i];
        if (r.type === 4) { walk(r.cssRules, (r.conditionText || r.media.mediaText)); continue; }
        if (r.type === 12 || r.type === 13) continue; // @keyframes / @supports 不展开
        if (!r.selectorText) continue;
        var txt = r.cssText, a = txt.indexOf('{'), b = txt.lastIndexOf('}'), decl = {}, resolved = {}, pending = false;
        if (a >= 0 && b > a) {
          splitTop(txt.slice(a + 1, b), ';').forEach(function (raw) {
            var c = raw.indexOf(':'); if (c < 0) return;
            var k = raw.slice(0, c).trim(), v = raw.slice(c + 1).trim();
            // 浏览器序列化含 var() 的简写时，会把它拆成一批取值为空的长写属性——这类空键没有信息量，跳过并留注
            if (k && v !== '') { decl[k] = v; resolved[k] = resolve(v); }
            else if (k && v === '') pending = true;
          });
        }
        if (pending) out.push({ selector: r.selectorText, note: '此规则的简写声明值含 var()，浏览器序列化为一组空的长写属性；以 index.html 源码为准' });
        out.push({ media: media || undefined, selector: r.selectorText, decl: decl, resolved: resolved });
      }
    }
    for (var s = 0; s < document.styleSheets.length; s++) {
      try { walk(document.styleSheets[s].cssRules, null); } catch (e) { out.push({ error: String(e) }); }
    }
    return out;
  }
  function symbols() {
    var out = [];
    var syms = document.querySelectorAll('symbol');
    for (var i = 0; i < syms.length; i++) {
      var items = [];
      for (var j = 0; j < syms[i].children.length; j++) {
        var c = syms[i].children[j], o = { tag: c.tagName.toLowerCase() };
        for (var k = 0; k < c.attributes.length; k++) {
          var a = c.attributes[k].name;
          if (a !== 'class') o[a] = c.attributes[k].value;
        }
        items.push(o);
      }
      out.push({ id: syms[i].id, viewBox: syms[i].getAttribute('viewBox'), items: items });
    }
    return out;
  }

  // ---- 取数/截图期间关闭过渡与动画 ----
  // 页面不可见时 CSS 过渡会冻结在起点，计算样式读到的是旧值（如切换主题/页签后颜色仍为上一态）。
  // 只去掉过渡过程，终值与原型一致；不动任何样式声明。
  function freeze(on) {
    var id = '__cbx_no_trans', el = document.getElementById(id);
    if (on && !el) {
      el = document.createElement('style'); el.id = id;
      el.textContent = '*,*::before,*::after{transition:none!important;animation:none!important}';
      document.head.appendChild(el);
    } else if (!on && el) { el.remove(); }
  }

  // ---- 截图期间保持菜单打开 ----
  // 原型在 window blur/resize、内容区滚动等时机自动关菜单；截图动作会触发失焦。
  // 同一目标上的监听器按注册顺序执行，事后注册的拦截器拦不住原型先注册的监听器，
  // 故改用快照恢复：菜单打开时记下内容/样式/类名，检测到被关闭立即原样恢复。
  var holdSnap = null, holdObs = null, HOLD_IDS = ['ctxMenu', 'ctxSub'];
  function holdRestore() {
    for (var i = 0; i < HOLD_IDS.length; i++) {
      var id = HOLD_IDS[i], snap = holdSnap && holdSnap[id], el = document.getElementById(id);
      if (!snap || !el || el.classList.contains('open')) continue;
      el.innerHTML = snap.html;
      if (snap.style === null) el.removeAttribute('style'); else el.setAttribute('style', snap.style);
      el.classList.add('open');
    }
  }
  function hold(on) {
    if (on) {
      if (holdObs) return;
      holdSnap = {};
      HOLD_IDS.forEach(function (id) {
        var el = document.getElementById(id);
        if (el.classList.contains('open')) holdSnap[id] = { html: el.innerHTML, style: el.getAttribute('style') };
      });
      if (!Object.keys(holdSnap).length) { holdSnap = null; return; }
      holdObs = new MutationObserver(holdRestore);
      HOLD_IDS.forEach(function (id) { holdObs.observe(document.getElementById(id), { attributes: true, childList: true, attributeFilter: ['class', 'style'] }); });
    } else if (holdObs) {
      holdObs.disconnect(); holdObs = null; holdSnap = null;
    }
  }

  // ---- 状态切换（只切到该面的呈现状态，不改任何样式值） ----
  function theme(name) { document.body.setAttribute('data-theme', name); }
  function showPage(name) {
    var b = document.querySelector('#mainTabs button[data-page="' + name + '"]');
    if (b) b.click();
    var c = document.querySelector('#content'); if (c) c.scrollTop = 0;
  }
  function closeMenus() { document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true })); }
  function openModal(id) {
    closeMenus();
    var m = document.getElementById(id);
    if (m) m.classList.add('open');
    return !!m;
  }
  function flyout(open) {
    var f = document.querySelector('#flyout');
    if (open) f.classList.add('open'); else f.classList.remove('open');
  }
  function flyPane(name) {
    var b = document.querySelector('#flyTabs button[data-pane="' + name + '"]');
    if (b) b.click();
  }
  // 右键菜单：对 sel 匹配的第 idx 个元素派发真实 contextmenu 事件（走原型自身的监听器）
  function openCtx(sel, idx) {
    closeMenus();
    var el = document.querySelectorAll(sel)[idx || 0];
    if (!el) return 'not found: ' + sel;
    var r = el.getBoundingClientRect();
    el.dispatchEvent(new MouseEvent('contextmenu', { bubbles: true, cancelable: true, clientX: r.left + 20, clientY: r.top + 10 }));
    return document.querySelector('#ctxMenu').classList.contains('open');
  }
  // 按钮下拉菜单：对按钮派发真实 click（走原型自身的监听器）
  function clickBtn(sel) {
    var el = document.querySelector(sel);
    if (!el) return 'not found: ' + sel;
    var r = el.getBoundingClientRect();
    el.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true, clientX: r.left + 10, clientY: r.top + 10 }));
    return document.querySelector('#ctxMenu').classList.contains('open');
  }
  // 二级子菜单：点击一级项（仅含 sub 的项会打开子菜单，其余项会执行动作——故只点 label 精确匹配的项）
  function openSub(label) {
    var items = document.querySelectorAll('#ctxMenu .ctx-item'), hit = null;
    for (var i = 0; i < items.length; i++) if (items[i].textContent.trim() === label) hit = items[i];
    if (!hit) return 'not found: ' + label;
    hit.click();
    return document.querySelector('#ctxSub').classList.contains('open');
  }

  // ---- 面清单：make 负责把页面切到该面状态；root=取数范围；origin=坐标原点 ----
  var SURFACES = [
    { key: 'page-proxy', make: function () { flyout(false); showPage('proxy'); }, root: '#page-proxy', origin: '#mainWin' },
    { key: 'page-rules', make: function () { flyout(false); showPage('rules'); }, root: '#page-rules', origin: '#mainWin' },
    { key: 'page-conn', make: function () { flyout(false); showPage('conn'); }, root: '#page-conn', origin: '#mainWin' },
    { key: 'page-logs', make: function () { flyout(false); showPage('logs'); }, root: '#page-logs', origin: '#mainWin' },
    { key: 'page-net', make: function () { flyout(false); showPage('net'); }, root: '#page-net', origin: '#mainWin' },
    { key: 'page-settings', make: function () { flyout(false); showPage('settings'); }, root: '#page-settings', origin: '#mainWin' },
    { key: 'win-proxy', shotOnly: true, make: function () { flyout(false); showPage('proxy'); }, root: '#mainWin', origin: '#mainWin' },
    { key: 'win-rules', shotOnly: true, make: function () { flyout(false); showPage('rules'); }, root: '#mainWin', origin: '#mainWin' },
    { key: 'win-conn', shotOnly: true, make: function () { flyout(false); showPage('conn'); }, root: '#mainWin', origin: '#mainWin' },
    { key: 'win-logs', shotOnly: true, make: function () { flyout(false); showPage('logs'); }, root: '#mainWin', origin: '#mainWin' },
    { key: 'win-net', shotOnly: true, make: function () { flyout(false); showPage('net'); }, root: '#mainWin', origin: '#mainWin' },
    { key: 'win-settings', shotOnly: true, make: function () { flyout(false); showPage('settings'); }, root: '#mainWin', origin: '#mainWin' },
    { key: 'titlebar', make: function () { flyout(false); showPage('proxy'); }, root: '#mainWin .titlebar', origin: '#mainWin' },
    { key: 'tabs', make: function () { flyout(false); showPage('proxy'); }, root: '#mainWin .tabs', origin: '#mainWin' },
    { key: 'statusbar', make: function () { flyout(false); showPage('proxy'); }, root: '#mainWin .statusbar', origin: '#mainWin' },
    { key: 'infobar-guard', make: function () { flyout(false); showPage('proxy'); }, root: '#guardInfobar', origin: '#mainWin' },
    { key: 'flyout-nodes', make: function () { flyout(true); flyPane('nodes'); }, root: '#flyout', origin: '#flyout' },
    { key: 'flyout-hist', make: function () { flyout(true); flyPane('hist'); }, root: '#flyout', origin: '#flyout' },
    { key: 'menu-tray', make: function () { flyout(false); showPage('proxy'); return openCtx('#trayHotspot'); }, root: '#ctxMenu', origin: '#ctxMenu' },
    { key: 'menu-tray-tun', make: function () { if (openCtx('#trayHotspot') !== true) return 'tray menu not open'; return openSub('TUN'); }, root: '#ctxSub', origin: '#ctxSub' },
    { key: 'menu-tray-copy', make: function () { if (openCtx('#trayHotspot') !== true) return 'tray menu not open'; return openSub('复制代理命令'); }, root: '#ctxSub', origin: '#ctxSub' },
    { key: 'menu-node', make: function () { flyout(false); showPage('proxy'); return openCtx('#page-proxy .nrow'); }, root: '#ctxMenu', origin: '#ctxMenu' },
    { key: 'menu-sub', make: function () { flyout(false); showPage('net'); return openCtx('#page-net .subm-row'); }, root: '#ctxMenu', origin: '#ctxMenu' },
    { key: 'menu-conn', make: function () { flyout(false); showPage('conn'); return openCtx('#page-conn .conn-row2'); }, root: '#ctxMenu', origin: '#ctxMenu' },
    { key: 'menu-log', make: function () { flyout(false); showPage('logs'); return openCtx('#page-logs #logBox tr', 1); }, root: '#ctxMenu', origin: '#ctxMenu' },
    { key: 'menu-copycmd', make: function () { flyout(false); showPage('proxy'); return clickBtn('#copyCmdBtn'); }, root: '#ctxMenu', origin: '#ctxMenu' },
    { key: 'menu-machine', make: function () { flyout(false); showPage('proxy'); return clickBtn('#machineBtn'); }, root: '#ctxMenu', origin: '#ctxMenu' },
    { key: 'menu-app', make: function () { flyout(false); showPage('proxy'); return clickBtn('#appMenuBtn'); }, root: '#ctxMenu', origin: '#ctxMenu' },
    { key: 'modal-about', make: function () { flyout(false); return openModal('aboutMask'); }, root: '#aboutMask', origin: '#aboutMask' },
    { key: 'modal-merge', make: function () { flyout(false); return openModal('mergeMask'); }, root: '#mergeMask', origin: '#mergeMask' }
  ];

  // 切到该面状态 → 等过渡/布局稳定 → 取数（同步执行，返回面数据）
  function doCapture(s) {
    var how, res;
    freeze(true); hold(false);
    try { closeMenus(); how = s.make(); } catch (e) { return { key: s.key, error: 'make: ' + e }; }
    spin(SETTLE_MS);
    if (s.key.indexOf('menu-') === 0) hold(true);
    try { res = extract(s.key, s.root, s.origin); } catch (e) { res = { key: s.key, error: String(e) }; }
    res.state = how === true || how === undefined ? undefined : String(how);
    return res;
  }
  function finish() { hold(false); closeMenus(); flyout(false); }
  function common(name) {
    var vars = cssVars();
    return { source: 'design-mockup/index.html', theme: name, dpr: window.devicePixelRatio,
      viewport: window.innerWidth + 'x' + window.innerHeight, ua: navigator.userAgent,
      note: 'CSS 逻辑像素；提取器 design-mockup/baseline/extract-styles.js（提取期间关闭过渡与动画，读终值；等待不依赖定时器，后台页面同样可用）；'
        + '元素坐标相对各面 origin。font/box/layout 的属性值与显式尺寸（ew/eh）跨平台稳定；盒坐标 b 与字面盒 ink 取决于本机字体行盒'
        + '（随平台与浏览器版本浮动），仅供阅读定位——盒级比对须用目标平台现场提取的同名数据（index.html?extract=<保存端>）',
      vars: vars, cssRules: cssRules(vars), symbols: symbols() };
  }

  window.__cbxExtract = {
    freeze: freeze,
    hold: hold,
    theme: theme,
    surfaces: SURFACES.map(function (s) { return s.key; }),
    // 只切到该面状态（截图用），等动画结束后回该面根的视口坐标 [x,y,w,h]
    state: function (key) {
      var s = SURFACES.filter(function (x) { return x.key === key; })[0];
      return new Promise(function (resolve) {
        if (!s) return resolve({ error: 'unknown surface ' + key });
        macro(function () {
          var how;
          freeze(true); hold(false);
          try { closeMenus(); how = s.make(); } catch (e) { return resolve({ error: String(e) }); }
          spin(SETTLE_MS);
          if (s.key.indexOf('menu-') === 0) hold(true);
          var el = document.querySelector(s.root);
          if (!el) return resolve({ error: 'not found ' + s.root });
          var inner = el.querySelector('.modal') || el, r = inner.getBoundingClientRect();
          resolve({ state: how === true || how === undefined ? undefined : String(how),
            rootSel: s.root, inMain: !!inner.closest('#mainWin'),
            clip: [Math.round(r.left), Math.round(r.top), Math.round(r.width), Math.round(r.height)] });
        });
      });
    },
    // 单面提取（切到该面状态、等动画结束后取数）→ Promise<surface>
    one: function (key) {
      var s = SURFACES.filter(function (x) { return x.key === key; })[0];
      return new Promise(function (resolve) {
        if (!s) return resolve({ error: 'unknown surface ' + key });
        macro(function () { var res = doCapture(s); finish(); resolve(res); });
      });
    },
    // 整套提取：主题 → 各面 → POST 到保存端（url 形如 http://127.0.0.1:8322/save）→ Promise<摘要>
    run: function (themeName, saveUrl) {
      var summary = window.__cbxResult = { theme: themeName, done: 0, total: SURFACES.length, errors: [], notOpen: [] };
      return new Promise(function (resolve) {
        macro(function () {
          var surfaces = {};
          freeze(true); theme(themeName); finish();
          (function next(i) {
            if (i >= SURFACES.length) {
              finish();
              var head = common(themeName), payload = JSON.stringify({ meta: head, surfaces: surfaces });
              summary.bytes = payload.length;
              return fetch(saveUrl + '?f=prototype-styles.' + themeName + '.json', { method: 'POST', body: payload })
                .then(function (r) { summary.saved = r.ok; resolve(summary); },
                  function (e) { summary.saved = false; summary.saveError = String(e); resolve(summary); });
            }
            var s = SURFACES[i], res;
            if (!s.shotOnly) {
              res = doCapture(s);
              if (res.error) summary.errors.push(s.key + ': ' + res.error);
              if (res.state) summary.notOpen.push(s.key + ': ' + res.state);
              surfaces[s.key] = res;
            }
            summary.done = i + 1;
            macro(function () { next(i + 1); });
          })(0);
        });
      });
    },
    // 当前主题整套 → Promise<JSON 字符串>（控制台复现用）
    dump: function () {
      return new Promise(function (resolve) {
        macro(function () {
          var surfaces = {};
          freeze(true); finish();
          (function next(i) {
            if (i >= SURFACES.length) {
              finish();
              return resolve(JSON.stringify({ meta: common(document.body.getAttribute('data-theme') || 'light'), surfaces: surfaces }));
            }
            if (!SURFACES[i].shotOnly) surfaces[SURFACES[i].key] = doCapture(SURFACES[i]);
            macro(function () { next(i + 1); });
          })(0);
        });
      });
    }
  };

})();
