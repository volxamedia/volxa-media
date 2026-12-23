#!/usr/bin/env node
/* Plays the browser version for real: keyboard, touch on emulated phones, and a standard gamepad.
   Needs Playwright with Chromium. node tools/test_web_play.js [screenshot folder] [recorded run .json] */
const { chromium, devices } = require('playwright');
const http = require('http'), fs = require('fs'), path = require('path');
const WEB = path.join(__dirname, '..', 'web'), OUT = process.argv[2], RUN = process.argv[3];
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.mp3': 'audio/mpeg', '.png': 'image/png', '.webmanifest': 'application/manifest+json' };
const server = http.createServer((q, s) => { let f = path.join(WEB, decodeURIComponent(q.url.split('?')[0])); if (f.endsWith('/')) f += 'index.html';
  fs.readFile(f, (e, d) => { s.writeHead(e ? 404 : 200, { 'content-type': TYPES[path.extname(f)] || 'text/plain' }); s.end(e ? '' : d); }); });
let bad = 0; const ok = (c, t) => { console.log((c ? 'PASS  ' : 'FAIL  ') + t); if (!c) bad++; };
const st = p => p.evaluate(() => { const G = SKYBREAK, q = G.p; return { screen: G.screen, x: q.x, y: q.y, z: q.z, v: q.speed, vu: q.vu, state: q.state, yaw: G.yaw, dev: G.input.device, dj: q.djump, sliding: q.sliding, trick: q.trick, t: q.time, combo: q.combo, n: G.lv.n }; });
const until = (p, f, ms = 9000) => p.waitForFunction(f, null, { timeout: ms, polling: 16 }).then(() => true, () => false);

async function open(b, opt, errs, init) {
  const c = await b.newContext(opt), p = await c.newPage(); p.on('pageerror', e => errs.push(e.message)); p.on('console', m => m.type() === 'error' && errs.push(m.text())); p.on('response', r => r.status() >= 400 && errs.push(r.url()));
  if (init) await p.addInitScript(init); await p.goto(URL_); await p.waitForFunction(() => window.SKYBREAK && SKYBREAK.frames > 2, null, { timeout: 20000 });
  await p.evaluate(() => { SKYBREAK.save.settings.quality = 0; SKYBREAK.quality(); SKYBREAK.r.scale = SKYBREAK.auto = .3; }); return p;      // software rendering: keep it light
}
const shot = async (p, n) => { if (OUT) await p.screenshot({ path: path.join(OUT, n + '.png') }); };
let URL_;

async function keyboard(b) {
  const errs = [], p = await open(b, { viewport: { width: 1280, height: 720 } }, errs); await shot(p, 'desktop_menu');
  await p.keyboard.press('Enter'); ok(await until(p, () => SKYBREAK.screen === 'play'), 'keyboard: Enter starts the level'); await p.waitForTimeout(400);
  const a = await st(p); await p.keyboard.down('ShiftLeft'); await p.keyboard.down('KeyW'); ok(await until(p, () => SKYBREAK.p.speed > 9), 'keyboard: sprint');
  await p.keyboard.down('Space'); const j = await until(p, () => SKYBREAK.p.vu > 5, 3000); await p.keyboard.up('Space'); ok(j, 'keyboard: jump'); await p.keyboard.up('KeyW');
  await p.keyboard.press('KeyP'); ok(await until(p, () => SKYBREAK.screen === 'pause'), 'keyboard: pause'); const t = (await st(p)).t; await p.waitForTimeout(300); ok((await st(p)).t === t, 'pause stops the clock'); await shot(p, 'desktop_pause');
  for (const s of ['settings', 'levels']) { await p.click(`[data-a=${s}]`); await p.waitForTimeout(100); await shot(p, 'desktop_' + s); await p.keyboard.press('Escape'); }
  await p.click('[data-a=menu]'); await p.click('[data-a=controls]'); await p.waitForTimeout(100); await shot(p, 'desktop_controls'); await p.keyboard.press('Escape'); await p.click('[data-a=custom]'); await p.waitForTimeout(200); await shot(p, 'desktop_runner');
  const all = await p.evaluate(() => { const G = SKYBREAK, slow = []; for (let n = 1; n <= 100; n++) { const t = performance.now(); G.load(n); G.present(1 / 60, 1); const e = G.r.gl.getError(), d = performance.now() - t; if (e || d > 1500 || !G.course.tris) slow.push([n, e, d | 0]); } return slow; });
  ok(!all.length, 'all 100 levels load and draw ' + JSON.stringify(all));
  if (RUN) { // a complete recorded run through the real game loop, then reload
    const r = JSON.parse(fs.readFileSync(RUN))[0]; await p.evaluate(r => { const G = SKYBREAK; G.save.unlocked = Math.max(G.save.unlocked, r.n); G.play(r.n); let k = 0; G.auto_in = i => { const row = r.rec[k++]; if (row) r.keys.forEach((q, j) => i[q] = row[j]); else i.clear(); }; const present = G.present; G.present = () => {}; const f = performance.now(); for (let i = 0; i < 30000 && G.screen === 'play'; i++) { G.step(); G.t += 1 / 60; } G.present = present; }, r);
    ok(await until(p, () => SKYBREAK.screen === 'results'), `a full run of level ${r.n} reaches the results screen`); await p.waitForTimeout(400); await shot(p, 'desktop_results');
    await p.reload(); await p.waitForFunction(() => window.SKYBREAK && SKYBREAK.frames > 2, null, { timeout: 20000 }); const s = await p.evaluate(n => { const s = SKYBREAK.save; return [s.best[n] > 0, (s.ghosts[n] || '').length > 100, s.unlocked > n]; }, r.n); ok(s.every(Boolean), 'best time, ghost and unlock survive a reload');
  }
  ok(!errs.length, 'keyboard: no errors ' + errs.slice(0, 3).join(' | ')); await p.context().close();
}

async function phone(b, name) {
  const errs = [], p = await open(b, { ...devices[name] }, errs), z = p.viewportSize(), cdp = await p.context().newCDPSession(p), T = (type, pts) => cdp.send('Input.dispatchTouchEvent', { type, touchPoints: pts.map(([id, x, y]) => ({ id, x, y })) });
  await shot(p, name.replace(/ /g, '_') + '_menu'); const inside = await p.evaluate(() => [...document.querySelectorAll('#menu button')].every(e => { const r = e.getBoundingClientRect(); return r.left >= 0 && r.right <= innerWidth + 1 && r.height >= 40; })); ok(inside, name + ': menu buttons fit and are finger sized');
  await p.tap('[data-a=continue]'); ok(await until(p, () => SKYBREAK.screen === 'play' && !document.getElementById('touch').hidden), name + ': tap to play shows the touch controls'); await p.waitForTimeout(300);
  const keys = await p.evaluate(() => { SKYBREAK.load(95); SKYBREAK.go('play'); const o = [...document.querySelectorAll('#touch .k,#touch .mini')].filter(e => !e.hidden).map(e => { const r = e.getBoundingClientRect(); return [e.dataset.a, r.left, r.top, r.right, r.bottom]; }); return o; });
  const clash = keys.some((a, i) => a[1] < 0 || a[2] < 0 || a[3] > z.width || a[4] > z.height || keys.some((c, j) => j > i && a[1] < c[3] - 3 && c[1] < a[3] - 3 && a[2] < c[4] - 3 && c[2] < a[4] - 3 && Math.hypot((a[1] + a[3] - c[1] - c[3]) / 2, (a[2] + a[4] - c[2] - c[4]) / 2) < (a[3] - a[1] + c[3] - c[1]) / 2 - 3)); ok(keys.length === 8 && !clash, name + ': all 8 buttons on screen, none overlapping');
  await p.waitForTimeout(200); await shot(p, name.replace(/ /g, '_') + '_buttons'); await p.evaluate(() => { SKYBREAK.load(1); SKYBREAK.go('play'); }); await p.waitForTimeout(300);
  const c = Object.fromEntries(keys.map(k => [k[0], [(k[1] + k[3]) / 2, (k[2] + k[4]) / 2]])), sx = z.width * .2, sy = z.height * .7;
  await T('touchStart', [[1, sx, sy]]); await T('touchMove', [[1, sx, sy - 80]]); ok(await until(p, () => SKYBREAK.p.speed > 9), name + ': thumb stick sprints');
  await T('touchStart', [[1, sx, sy - 80], [2, ...c.jump]]); ok(await until(p, () => SKYBREAK.p.vu > 5, 3000), name + ': jump while running'); await shot(p, name.replace(/ /g, '_') + '_play');
  const y = (await st(p)).yaw; await T('touchMove', [[1, sx, sy - 80], [2, c.jump[0] - 60, c.jump[1]]]); await p.waitForTimeout(150); ok(Math.abs((await st(p)).yaw - y) > .02, name + ': dragging from a button turns the camera');
  await T('touchEnd', []); await p.waitForTimeout(500); await T('touchStart', [[3, ...c.pause]]); await T('touchEnd', []); ok(await until(p, () => SKYBREAK.screen === 'pause'), name + ': pause button'); await shot(p, name.replace(/ /g, '_') + '_pause');
  ok(!errs.length, name + ': no errors ' + errs.slice(0, 3).join(' | ')); await p.context().close();
}

async function gamepad(b) {
  const errs = [], p = await open(b, { viewport: { width: 1920, height: 1080 } }, errs, () => { window.PAD = { id: 'Xbox Wireless Controller', connected: true, mapping: 'standard', axes: [0, 0, 0, 0], buttons: Array.from({ length: 17 }, () => ({ pressed: false, value: 0 })) }; navigator.getGamepads = () => [window.PAD]; });
  const press = async (i, on) => p.evaluate(([i, on]) => { PAD.buttons[i] = { pressed: on, value: on ? 1 : 0 }; }, [i, on]), tap = async i => { await press(i, true); await p.waitForTimeout(180); await press(i, false); await p.waitForTimeout(180); }, axis = (i, v) => p.evaluate(([i, v]) => { PAD.axes[i] = v; }, [i, v]);
  await tap(13); await tap(12); await tap(0); ok(await until(p, () => SKYBREAK.screen === 'play'), 'gamepad: menu with d-pad and A'); await p.waitForTimeout(300);
  await axis(1, -1); ok(await until(p, () => SKYBREAK.p.speed > 9), 'gamepad: stick sprints'); await press(0, true); ok(await until(p, () => SKYBREAK.p.vu > 5, 3000), 'gamepad: A jumps'); await press(0, false); await shot(p, 'tv_play');
  const y = (await st(p)).yaw; await axis(2, 1); await p.waitForTimeout(400); await axis(2, 0); ok((await st(p)).yaw < y - .1, 'gamepad: right stick looks'); await axis(1, 0); ok((await p.textContent('#moves')).includes('A'), 'gamepad: labels show its buttons');
  await tap(9); ok(await until(p, () => SKYBREAK.screen === 'pause'), 'gamepad: menu button pauses'); await tap(1); ok(await until(p, () => SKYBREAK.screen === 'play'), 'gamepad: B resumes');
  await p.evaluate(() => { navigator.getGamepads = () => []; }); ok(await until(p, () => SKYBREAK.screen === 'pause'), 'gamepad: unplugging pauses'); ok(!errs.length, 'gamepad: no errors ' + errs.slice(0, 3).join(' | ')); await p.context().close();
}

server.listen(0, '127.0.0.1', async () => {
  URL_ = `http://127.0.0.1:${server.address().port}/`; const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  try { await keyboard(b); await gamepad(b); for (const n of ['iPhone 14 Pro Max landscape', 'iPhone SE', 'Pixel 7']) await phone(b, n); } catch (e) { ok(false, e.stack); }
  await b.close(); server.close(); console.log(bad ? bad + ' PROBLEMS' : 'WEB VERSION PLAYS ON KEYBOARD, TOUCH AND GAMEPAD'); process.exit(bad ? 1 : 0);
});
