// Web build check (local only): headless Edge loads http://127.0.0.1:8060/ (serve-web.js must be
// running), waits for the game, screenshots the menu, taps the daily puzzle, screenshots again and
// reports console errors. Uses the DevTools protocol directly (Node 22 has WebSocket built in).
// Usage: node toolchain/scripts/web-check.js   -> builds/qa/web_*.png
const { spawn } = require('child_process');
const fs = require('fs');
const path = require('path');
const os = require('os');

const EDGE = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';
const OUT = path.resolve(__dirname, '..', '..', 'builds', 'qa');
const PORT = 9333;
const W = 432, H = 936;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function main() {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'webcheck-'));
  const edge = spawn(EDGE, ['--headless=new', `--remote-debugging-port=${PORT}`, `--user-data-dir=${profile}`,
    '--no-first-run', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', `--window-size=${W},${H}`, 'about:blank'],
    { stdio: 'ignore' });
  let targets;
  for (let i = 0; i < 60 && !targets; i++) {
    try { targets = await (await fetch(`http://127.0.0.1:${PORT}/json`)).json(); } catch { await sleep(500); }
  }
  const page = targets.find((t) => t.type === 'page');
  const ws = new WebSocket(page.webSocketDebuggerUrl);
  await new Promise((r) => ws.addEventListener('open', r));
  let id = 0;
  const pending = new Map();
  const errors = [];
  ws.addEventListener('message', (ev) => {
    const msg = JSON.parse(ev.data);
    if (msg.id && pending.has(msg.id)) { pending.get(msg.id)(msg.result || msg.error); pending.delete(msg.id); }
    if (msg.method === 'Runtime.exceptionThrown') errors.push(msg.params.exceptionDetails.text);
    if (msg.method === 'Runtime.consoleAPICalled' && msg.params.type === 'error') errors.push(msg.params.args.map((a) => a.value).join(' '));
  });
  const send = (method, params = {}) => new Promise((r) => { const i = ++id; pending.set(i, r); ws.send(JSON.stringify({ id: i, method, params })); });
  const shot = async (name) => {
    const res = await send('Page.captureScreenshot', { format: 'png' });
    fs.writeFileSync(path.join(OUT, name), Buffer.from(res.data, 'base64'));
    console.log('screenshot', name);
  };
  const tap = async (x, y) => {
    await send('Input.dispatchMouseEvent', { type: 'mousePressed', x, y, button: 'left', clickCount: 1 });
    await sleep(80);
    await send('Input.dispatchMouseEvent', { type: 'mouseReleased', x, y, button: 'left', clickCount: 1 });
  };

  await send('Runtime.enable');
  await send('Emulation.setDeviceMetricsOverride', { width: W, height: H, deviceScaleFactor: 1, mobile: true });
  const t0 = Date.now();
  await send('Page.navigate', { url: 'http://127.0.0.1:8060/index.html' });
  // Godot's page hides (or removes) its #status overlay once the engine runs.
  let ready = false;
  for (let i = 0; i < 240 && !ready; i++) {
    await sleep(500);
    const r = await send('Runtime.evaluate', { expression: "(() => { const s = document.getElementById('status'); return !s || getComputedStyle(s).visibility === 'hidden' || getComputedStyle(s).display === 'none'; })()", returnByValue: true });
    ready = r && r.result && r.result.value === true;
  }
  console.log(ready ? `game running after ${((Date.now() - t0) / 1000).toFixed(1)} s` : 'game did NOT start within 120 s');
  await sleep(3000);
  await shot('web_1_menu.png');
  await tap(W / 2, Math.round(H * 0.278));   // the daily puzzle button (y 650 of 2340 in game units)
  await sleep(5000);
  await shot('web_2_daily.png');
  console.log(errors.length ? `console errors:\n  ${errors.join('\n  ')}` : 'no console errors');
  await send('Browser.close').catch(() => {});
  ws.close();
  setTimeout(() => { try { edge.kill(); } catch {} process.exit(0); }, 1000);
}

main().catch((e) => { console.error(e); process.exit(1); });
