#!/usr/bin/env node
/* 原型样式基线提取（一条命令复现）：自起静态服务 → 无头 Chromium 加载 index.html →
 * 浅深各提取一遍 → 写出 prototype-styles.{light,dark}.json（与页面内 JSON.stringify 同格式）。
 *
 * 用法（在本目录）：node extract.mjs
 * 浏览器：环境变量 CBX_CHROME 指定 Chromium 系可执行文件；缺省自动查找 Playwright 缓存的
 * chrome-headless-shell。固定视口 1320×900、缩放 1，与既有基线同条件。
 * 任一面取数出错即以非 0 退出，不覆盖既有基线。
 */
import { spawn } from 'node:child_process';
import { createServer } from 'node:http';
import { existsSync, mkdtempSync, readdirSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { homedir, tmpdir } from 'node:os';
import { dirname, extname, join, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const MOCKUP = resolve(HERE, '..');
const VIEWPORT = { width: 1320, height: 900 };
const MIME = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8', '.svg': 'image/svg+xml', '.png': 'image/png', '.woff2': 'font/woff2' };

function findBrowser() {
  if (process.env.CBX_CHROME) return process.env.CBX_CHROME;
  const cache = join(homedir(), 'Library', 'Caches', 'ms-playwright');
  if (!existsSync(cache)) return null;
  const shells = readdirSync(cache).filter((n) => n.startsWith('chromium_headless_shell-')).sort().reverse();
  for (const name of shells) {
    for (const bin of ['chrome-headless-shell-mac-arm64/chrome-headless-shell', 'chrome-headless-shell-mac-x64/chrome-headless-shell',
      'chrome-headless-shell-linux64/chrome-headless-shell']) {
      const p = join(cache, name, bin);
      if (existsSync(p)) return p;
    }
  }
  return null;
}

function serve(root) {
  const base = root + sep;
  return new Promise((ok) => {
    const server = createServer((req, res) => {
      let path;
      try { path = resolve(root, '.' + decodeURIComponent(new URL(req.url, 'http://x').pathname)); } catch { path = ''; }
      if (!path || !path.startsWith(base) || !existsSync(path) || !statSync(path).isFile()) { res.writeHead(404); return res.end(); }
      res.writeHead(200, { 'Content-Type': MIME[extname(path)] || 'application/octet-stream', 'Cache-Control': 'no-store' });
      res.end(readFileSync(path));
    });
    server.listen(0, '127.0.0.1', () => ok({ server, origin: 'http://127.0.0.1:' + server.address().port }));
  });
}

function connect(url) {
  return new Promise((ok, fail) => {
    const ws = new WebSocket(url);
    const pending = new Map(), waiters = [];
    let seq = 0;
    ws.onmessage = (ev) => {
      const msg = JSON.parse(ev.data);
      if (msg.id) {
        const p = pending.get(msg.id);
        pending.delete(msg.id);
        if (!p) return;
        msg.error ? p.fail(new Error(msg.error.message)) : p.ok(msg.result);
        return;
      }
      for (let i = 0; i < waiters.length; i++) {
        const w = waiters[i];
        if (w.method === msg.method && (w.sessionId === undefined || w.sessionId === msg.sessionId)) { waiters.splice(i, 1); w.ok(msg.params); }
      }
    };
    ws.onerror = () => fail(new Error('CDP 连接失败：' + url));
    ws.onopen = () => ok({
      send: (method, params = {}, sessionId) => new Promise((ok2, fail2) => {
        const id = ++seq;
        pending.set(id, { ok: ok2, fail: fail2 });
        ws.send(JSON.stringify({ id, method, params, sessionId }));
      }),
      once: (method, sessionId) => new Promise((ok2) => waiters.push({ method, sessionId, ok: ok2 })),
      close: () => ws.close()
    });
  });
}

function withTimeout(promise, ms, what) {
  let timer;
  return Promise.race([promise, new Promise((_, fail) => { timer = setTimeout(() => fail(new Error(what + '超时（' + ms + ' ms）')), ms); })])
    .finally(() => clearTimeout(timer));
}

// 页面内主流程：加载提取器 → 浅深各取一遍（返回各主题的 JSON 字符串）
async function pageMain() {
  await new Promise((ok, err) => {
    const s = document.createElement('script');
    s.src = 'baseline/extract-styles.js';
    s.onload = ok;
    s.onerror = () => err(new Error('加载 extract-styles.js 失败'));
    document.head.appendChild(s);
  });
  const out = {};
  for (const theme of ['light', 'dark']) {
    window.__cbxExtract.theme(theme);
    out[theme] = await window.__cbxExtract.dump();
  }
  return JSON.stringify(out);
}

async function main() {
  const browser = findBrowser();
  if (!browser) throw new Error('未找到 Chromium 系浏览器：请设环境变量 CBX_CHROME 指向可执行文件');
  const { server, origin } = await serve(MOCKUP);
  const profile = mkdtempSync(join(tmpdir(), 'cbx-baseline-'));
  const child = spawn(browser, ['--headless', '--disable-gpu', '--hide-scrollbars', '--force-device-scale-factor=1',
    '--window-size=' + VIEWPORT.width + ',' + VIEWPORT.height, '--remote-debugging-port=0', '--user-data-dir=' + profile,
    '--no-first-run', '--no-default-browser-check', '--disable-background-timer-throttling', '--disable-renderer-backgrounding',
    '--disable-backgrounding-occluded-windows', 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
  let cdp;
  try {
    const endpoint = await withTimeout(new Promise((ok, fail) => {
      let buf = '';
      child.stderr.on('data', (d) => {
        buf += d;
        const m = buf.match(/DevTools listening on (ws:\/\/\S+)/);
        if (m) ok(m[1]);
      });
      child.on('exit', (code) => fail(new Error('浏览器提前退出，退出码 ' + code)));
    }), 30000, '等待浏览器调试端点');
    cdp = await connect(endpoint);
    const { targetId } = await cdp.send('Target.createTarget', { url: 'about:blank' });
    const { sessionId } = await cdp.send('Target.attachToTarget', { targetId, flatten: true });
    await cdp.send('Page.enable', {}, sessionId);
    await cdp.send('Emulation.setDeviceMetricsOverride', { ...VIEWPORT, deviceScaleFactor: 1, mobile: false }, sessionId);
    const loaded = cdp.once('Page.loadEventFired', sessionId);
    await cdp.send('Page.navigate', { url: origin + '/index.html' }, sessionId);
    await withTimeout(loaded, 30000, '加载原型');
    const { result } = await withTimeout(cdp.send('Runtime.evaluate',
      { expression: '(' + pageMain.toString() + ')()', awaitPromise: true, returnByValue: true }, sessionId), 300000, '提取');
    if (result.exceptionDetails) throw new Error('页面内提取出错：' + JSON.stringify(result.exceptionDetails.exception?.description || result.exceptionDetails.text));
    const texts = JSON.parse(result.value);
    let failed = 0;
    for (const theme of ['light', 'dark']) {
      const doc = JSON.parse(texts[theme]);
      const keys = Object.keys(doc.surfaces);
      const bad = keys.filter((k) => doc.surfaces[k].error || doc.surfaces[k].state);
      const count = keys.reduce((n, k) => n + doc.surfaces[k].count, 0);
      console.log(theme + '：' + keys.length + ' 个面，' + count + ' 个元素，' + (bad.length ? '异常面 ' + bad.map((k) => k + '（' + (doc.surfaces[k].error || doc.surfaces[k].state) + '）').join('、') : '无异常面'));
      failed += bad.length;
      if (!bad.length) writeFileSync(join(HERE, 'prototype-styles.' + theme + '.json'), texts[theme]);
    }
    if (failed) throw new Error('有面取数异常，未写出对应主题的基线');
  } finally {
    cdp?.close();
    child.kill();
    server.close();
    rmSync(profile, { recursive: true, force: true });
  }
}

main().catch((e) => { console.error('提取失败：' + e.message); process.exit(1); });
