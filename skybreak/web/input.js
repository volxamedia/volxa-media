// Keyboard + mouse, gamepad and touch, merged into one state. The last device used decides the on-screen labels.
const NAMES = {
  keys: { jump: 'SPACE', slide: 'C', dash: 'Q', grapple: 'E', slow: 'F', trick: '1 2 3 4', restart: 'R', pause: 'P' },
  xbox: { jump: 'A', slide: 'B', dash: 'X', grapple: 'RT', slow: 'LB', trick: 'D-PAD', restart: 'VIEW', pause: 'MENU' },
  ps: { jump: '✕', slide: '○', dash: '□', grapple: 'R2', slow: 'L1', trick: 'D-PAD', restart: 'SHARE', pause: 'OPTIONS' },
  touch: { jump: 'JUMP', slide: 'SLIDE', dash: 'DASH', grapple: 'HOOK', slow: 'SLOW', trick: 'TRICK', restart: '↺', pause: 'II' },
};
const KEY = { Space: 'jump', KeyC: 'slide', ControlLeft: 'slide', ControlRight: 'slide', KeyQ: 'dash', KeyE: 'grapple', KeyF: 'slow', KeyR: 'restart', KeyP: 'pause', Tab: 'pause', Escape: 'pause',
  Digit1: 'trick1', Digit2: 'trick2', Digit3: 'trick3', Digit4: 'trick4' };
const PAD = ['jump', 'slide', 'dash', 'grapple', 'slow', 'dash', 'slide', 'grapple', 'restart', 'pause', null, null, 'trick1', 'trick2', 'trick3', 'trick4'];
const NAV = { ArrowUp: [0, -1], KeyW: [0, -1], ArrowDown: [0, 1], KeyS: [0, 1], ArrowLeft: [-1, 0], KeyA: [-1, 0], ArrowRight: [1, 0], KeyD: [1, 0] };

export class Input {
  constructor(game, layer, canvas) {
    Object.assign(this, { game, layer, canvas, held: new Set(), edge: new Set(), codes: new Set(), padHeld: new Set(), stick: [0, 0], look: [0, 0], trickN: 0, idle: 9, navT: 0, padSeen: false });
    this.device = matchMedia('(pointer:coarse)').matches ? 'touch' : 'keys';
    try { if ('gamepadInputEmulation' in navigator) navigator.gamepadInputEmulation = 'gamepad'; } catch (e) { /* only on Xbox */ }
    addEventListener('keydown', e => this.key(e, true)); addEventListener('keyup', e => this.key(e, false));
    addEventListener('mousemove', e => {
      if ((document.pointerLockElement === canvas || e.buttons & 1 && this.device === 'keys') && game.screen === 'play' && Math.abs(e.movementX) + Math.abs(e.movementY) < 600) { this.look[0] += e.movementX; this.look[1] += e.movementY; this.idle = 0; this.use('keys'); }
    });
    canvas.addEventListener('mousedown', e => {
      if (game.screen !== 'play' || this.device === 'touch') return; this.use('keys');
      if (!document.pointerLockElement) return this.lock();
      if (e.button === 2) this.down('slide');
    });
    addEventListener('mouseup', e => { if (e.button === 2) this.up('slide'); });
    addEventListener('contextmenu', e => e.preventDefault());
    document.addEventListener('pointerlockchange', () => { if (!document.pointerLockElement && this.locked && game.screen === 'play') game.go('pause'); this.locked = !!document.pointerLockElement; });
    addEventListener('blur', () => this.clear());
    for (const n of ['gesturestart', 'dblclick']) addEventListener(n, e => e.preventDefault(), { passive: false });
    this.touches = new Map(); this.buildTouch();
  }
  label(a) { return (NAMES[this.device] || NAMES.keys)[a]; }
  use(d) { if (this.device !== d) { this.device = d; this.game.onDevice(); } }
  lock() { if (this.device !== 'keys' || !this.canvas.requestPointerLock) return; try { const p = this.canvas.requestPointerLock(); if (p && p.catch) p.catch(() => {}); } catch (e) { /* keys still work */ } }
  clear() { this.held.clear(); this.edge.clear(); this.codes.clear(); this.stick = [0, 0]; this.look = [0, 0]; this.touches && this.dropTouches(); }
  down(a) { if (!this.held.has(a)) this.edge.add(a); this.held.add(a); }
  up(a) { this.held.delete(a); }
  key(e, on) {
    if (e.metaKey || e.altKey) return; const g = this.game, c = e.code;
    if (g.screen === 'play' || c === 'Tab' || c === 'Space' || c.startsWith('Arrow')) e.preventDefault();
    if (on && !e.repeat) { this.use('keys'); g.wake(); }
    if (g.screen !== 'play') {
      if (!on) return; if (NAV[c]) g.nav(...NAV[c]); else if (e.repeat) return;
      else if (c === 'Enter' || c === 'NumpadEnter' || c === 'Space') { e.preventDefault(); g.choose(); } else if (c === 'Escape' || c === 'Backspace' || c === 'KeyP' || c === 'Tab') g.cancel(); return;
    }
    if (on) this.codes.add(c); else this.codes.delete(c);
    const a = KEY[c]; if (a && !e.repeat) on ? this.down(a) : this.up(a);
  }
  // ---- touch: thumb stick appears under the left thumb; drag anywhere on the right to look, also from a button
  buildTouch() {
    const L = this.layer; L.innerHTML = '<div class="stick" hidden><b></b></div>'; this.pad = L.firstChild; this.keys = {};
    const put = (a, x, y, c) => { const d = document.createElement('div'); d.className = 'k'; d.style.cssText = `right:calc(var(--r) + var(--s)*${x});bottom:calc(var(--b) + var(--s)*${y});--c:${c}`; d.dataset.a = a; d.textContent = NAMES.touch[a]; L.append(d); this.keys[a] = d; };
    put('jump', .15, .15, '#59f2ff'); put('slide', 1.35, 0, '#ffcf40'); put('dash', .0, 1.4, '#ff4d9a'); put('trick', 1.2, 1.15, '#ffffff'); put('grapple', 2.5, .35, '#4dffa0'); put('slow', 2.35, 1.5, '#6f8dff');
    for (const [a, x, t] of [['pause', 0, 'II'], ['restart', 60, '↺']]) { const d = document.createElement('div'); d.className = 'mini'; d.style.right = `calc(var(--r) + ${x}px)`; d.dataset.a = a; d.textContent = t; L.append(d); }
    const at = e => { this.use('touch'); this.game.wake(); };
    L.addEventListener('pointerdown', e => {
      e.preventDefault(); at(e); const a = e.target.dataset.a, t = { x: e.clientX, y: e.clientY, a, el: a && e.target };
      if (e.pointerType === 'mouse' && this.device !== 'touch') return;
      try { L.setPointerCapture(e.pointerId); } catch (x) { /* synthetic events */ }
      if (a) { if (a === 'trick') this.edge.add('trick' + (this.trickN = this.trickN % 4 + 1)); else this.down(a); e.target.classList.add('on'); if (navigator.vibrate) navigator.vibrate(8); }
      else if (e.clientX < innerWidth * .45 && ![...this.touches.values()].some(q => q.stick)) { t.stick = true; this.pad.hidden = false; this.pad.style.left = t.x + 'px'; this.pad.style.top = t.y + 'px'; this.pad.firstChild.style.transform = ''; }
      this.touches.set(e.pointerId, t);
    });
    L.addEventListener('pointermove', e => {
      const t = this.touches.get(e.pointerId); if (!t) return;
      if (t.stick) {
        const R = this.pad.offsetWidth * .42 || 50; let x = e.clientX - t.x, y = e.clientY - t.y; const d = Math.hypot(x, y);
        if (d > R * 1.5) { const k = (d - R * 1.5) / d; t.x += x * k; t.y += y * k; this.pad.style.left = t.x + 'px'; this.pad.style.top = t.y + 'px'; x = e.clientX - t.x; y = e.clientY - t.y; }
        const k = Math.max(1, Math.hypot(x, y) / R); this.stick = [x / R / k, -y / R / k]; this.pad.firstChild.style.transform = `translate(${x / k}px,${y / k}px)`;
      } else { const k = 900 / Math.max(500, Math.min(innerWidth, 1100)) * 2.1; this.look[0] += (e.clientX - t.x) * k; this.look[1] += (e.clientY - t.y) * k; if (Math.abs(e.clientX - t.x) > 1) this.idle = 0; t.x = e.clientX; t.y = e.clientY; }
    });
    const end = e => { const t = this.touches.get(e.pointerId); if (!t) return; this.touches.delete(e.pointerId); if (t.stick) { this.stick = [0, 0]; this.pad.hidden = true; } if (t.a) { this.up(t.a); t.el.classList.remove('on'); } };
    L.addEventListener('pointerup', end); L.addEventListener('pointercancel', end);
  }
  dropTouches() { this.touches.clear(); this.pad.hidden = true; for (const k in this.keys) this.keys[k].classList.remove('on'); }
  // ---- gamepads have no events, so they are read once per frame
  poll(dt) {
    this.idle += dt; const g = this.game; let p = null;
    try { p = [...navigator.getGamepads()].find(q => q && q.connected && q.buttons.length > 9); } catch (e) { return; }
    if (!p) { if (this.padSeen) { this.padSeen = false; this.padHeld.clear(); this.stick = [0, 0]; if (g.screen === 'play') g.go('pause'); } return; }
    this.padSeen = true; const kind = /sony|dualsh|dualsense|054c|playstation/i.test(p.id) ? 'ps' : 'xbox';
    const dz = (x, y) => { const m = Math.hypot(x, y); return m < .16 ? [0, 0] : [x / m * Math.min(1, (m - .16) / .8), y / m * Math.min(1, (m - .16) / .8)]; };
    const L = dz(p.axes[0] || 0, p.axes[1] || 0), R = dz(p.axes[2] || 0, p.axes[3] || 0), now = new Set();
    p.buttons.forEach((b, i) => { if (b.pressed || b.value > .4) now.add(i); });
    if (now.size || L[0] || L[1] || R[0] || R[1]) { this.use(kind); if (now.size) g.wake(); }
    const mine = this.device === kind;
    const fresh = [...now].filter(i => !this.padHeld.has(i));
    if (g.screen === 'play') {
      if (mine) this.stick = [L[0], -L[1]];
      for (const i of fresh) if (PAD[i]) this.down(PAD[i]);
      for (const i of this.padHeld) if (!now.has(i) && PAD[i] && ![...now].some(j => PAD[j] === PAD[i])) this.up(PAD[i]);
      if (R[0] || R[1]) { this.idle = 0; const k = 1250 * dt; this.look[0] += R[0] * Math.abs(R[0]) * k; this.look[1] += R[1] * Math.abs(R[1]) * k * .7; }
    } else {
      this.navT -= dt; const x = now.has(14) ? -1 : now.has(15) ? 1 : Math.abs(L[0]) > .6 ? Math.sign(L[0]) : 0, y = now.has(12) ? -1 : now.has(13) ? 1 : Math.abs(L[1]) > .6 ? Math.sign(L[1]) : 0;
      if (!x && !y) this.navT = 0; else if (this.navT <= 0) { this.navT = this.navOn ? .13 : .32; g.nav(y ? 0 : x, y); } this.navOn = !!(x || y);
      if (fresh.includes(0)) g.choose(); else if (fresh.includes(1) || fresh.includes(9)) g.cancel();
    }
    this.padHeld = now; this.padObj = p;
  }
  rumble(a, ms) {
    try { if (this.device === 'touch') navigator.vibrate && navigator.vibrate(ms * .4); else if (this.padObj && this.device !== 'keys') this.padObj.vibrationActuator.playEffect('dual-rumble', { duration: ms, strongMagnitude: a, weakMagnitude: a * .7 }).catch(() => {}); } catch (e) { /* no motors */ }
  }
  // camera-relative stick -> the same input record the Blender game uses
  fill(i, yaw, g) {
    const C = this.codes, d = (a, b) => (C.has(a) || C.has(b) ? 1 : 0);
    let f = d('KeyW', 'ArrowUp') - d('KeyS', 'ArrowDown'), r = d('KeyD', 'ArrowRight') - d('KeyA', 'ArrowLeft'), run = C.has('ShiftLeft') || C.has('ShiftRight');
    if (!f && !r) { [r, f] = this.stick; run = Math.hypot(f, r) > .72; }
    r *= g; const c = Math.cos(yaw), s = Math.sin(yaw), x = c * f + s * r, y = s * f - c * r, n = Math.hypot(x, y), E = this.edge, H = this.held;
    i.wx = n > .05 ? x / n : 0; i.wy = n > .05 ? y / n : 0; i.sprint = run; i.jump = E.has('jump'); i.held = H.has('jump'); i.slide = E.has('slide'); i.slide_held = H.has('slide');
    i.dash = E.has('dash'); i.grap = H.has('grapple'); i.slow = E.has('slow'); i.trick = [1, 2, 3, 4].find(k => E.has('trick' + k)) || 0; i.ax = c; i.ay = s;
    if (n <= .05 && i.dash) { i.wx = c; i.wy = s; }
    E.clear();
  }
}
