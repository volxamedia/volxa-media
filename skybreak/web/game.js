// SKYBREAK for phones, consoles and desktop browsers. Movement and levels come from sim.js / levels.json,
// which are generated from the Blender game's own source, so both versions play the same.
import * as S from './sim.js';
import { Renderer, mat } from './gl.js';
import { Input } from './input.js';

const $ = id => document.getElementById(id), TAU = Math.PI * 2, clamp = (v, a, b) => Math.min(b, Math.max(a, v)), mix = (a, b, k) => a + (b - a) * k;
const MED = [['DIAMOND', '#8cf2ff'], ['GOLD', '#ffc726'], ['SILVER', '#c7d1e6'], ['BRONZE', '#d97a38']];
const clock = t => `${Math.floor(t / 60)}:${(t % 60).toFixed(2).padStart(5, '0')}`, medal = (T, t) => { const i = T.findIndex(v => t <= v); return i < 0 ? 4 : i; };
const css = c => `rgb(${c.map(v => Math.round(255 * Math.pow(clamp(v, 0, 1), 1 / 2.2))).join()})`, hue = t => [0, 1, 2].map(k => .55 + .45 * Math.sin(t * 5 + k * 2.1));
const wrap = a => S.$mod(a + Math.PI, TAU) - Math.PI, rnd = (a, b) => a + Math.random() * (b - a);
const HINT = [k => `${k('jump')} twice for a double jump, ${k('slide')} to slide. Jump at monkey bars and dotted walls to grab on`, () => 'Wall run: jump at a striped wall and hold forward', k => `Wall jump: press ${k('jump')} against a wall, again and again`,
  k => `Air dash: ${k('dash')} in the air, refreshed by touching a wall`, k => `Grapple: hold ${k('grapple')} near an anchor, let go to launch`, k => `Grind: land on a rail, ${k('jump')} and lean to hop to the next`,
  k => `Slam: ${k('slide')} in the air, higher falls bounce higher`, () => 'Gravity pads: run onto one to flip to the ceiling', k => `Time slow: ${k('slow')} slows every machine for 2 seconds`, k => `Phase dash: ${k('dash')} straight through glowing walls`];

// ------------------------------------------------------------------ quaternions [w,x,y,z]
const Q = {
  mul: (a, b) => [a[0] * b[0] - a[1] * b[1] - a[2] * b[2] - a[3] * b[3], a[0] * b[1] + a[1] * b[0] + a[2] * b[3] - a[3] * b[2], a[0] * b[2] - a[1] * b[3] + a[2] * b[0] + a[3] * b[1], a[0] * b[3] + a[1] * b[2] - a[2] * b[1] + a[3] * b[0]],
  ax: (x, y, z, a) => { const s = Math.sin(a / 2); return [Math.cos(a / 2), x * s, y * s, z * s]; },
  rot: (q, v) => { const [w, x, y, z] = q, tx = 2 * (y * v[2] - z * v[1]), ty = 2 * (z * v[0] - x * v[2]), tz = 2 * (x * v[1] - y * v[0]); return [v[0] + w * tx + y * tz - z * ty, v[1] + w * ty + z * tx - x * tz, v[2] + w * tz + x * ty - y * tx]; },
  slerp: (a, b, t) => { let d = a[0] * b[0] + a[1] * b[1] + a[2] * b[2] + a[3] * b[3], s = 1; if (d < 0) { d = -d; s = -1; } let p = 1 - t, q = t; if (d < .9995) { const o = Math.acos(d), n = Math.sin(o); p = Math.sin(p * o) / n; q = Math.sin(q * o) / n; }
    const r = a.map((v, i) => v * p + b[i] * q * s), l = Math.hypot(...r); return r.map(v => v / l); },
  euler: e => { const r = Math.PI / 360, a = e[0] * r, b = e[1] * r, c = e[2] * r; return Q.mul([Math.cos(c), 0, 0, Math.sin(c)], Q.mul([Math.cos(b), 0, Math.sin(b), 0], [Math.cos(a), Math.sin(a), 0, 0])); },
  eul3: e => Q.mul(Q.ax(0, 0, 1, e[2]), Q.mul(Q.ax(0, 1, 0, e[1]), Q.ax(1, 0, 0, e[0]))),
};

class Rig {                                     // eases every bone toward the target pose
  constructor(bones) { this.b = bones; this.cur = bones.map(() => [1, 0, 0, 0]); this.z = 0; this.out = new Float32Array(78 * 4); }
  apply(pose, dt, rate = 16, flip = null, snap = false) {
    const k = snap ? 1 : 1 - Math.exp(-rate * dt), ks = snap ? 1 : 1 - Math.exp(-11 * dt), W = []; this.z += ((pose._z || 0) - this.z) * k;
    this.b.forEach(([name, h, par], i) => {
      let q = this.cur[i] = Q.slerp(this.cur[i], Q.euler(pose[name] || [0, 0, 0]), name.startsWith('scarf') ? ks : k); if (i === 0 && flip) q = Q.mul(flip, q);
      const r = Q.rot(q, h); let t = [h[0] - r[0], h[1] - r[1], h[2] - r[2]]; if (i === 0) t[2] += this.z;
      if (par >= 0) { const p = W[par], v = Q.rot(p[0], t); t = [v[0] + p[1][0], v[1] + p[1][1], v[2] + p[1][2]]; q = Q.mul(p[0], q); }
      W.push([q, t]); const m = mat(q, t, 1); for (let e = 0; e < 3; e++) this.out.set([m[e], m[4 + e], m[8 + e], m[12 + e]], (i * 3 + e) * 4);
    }); this.W = W; return this.out;
  }
  point(i, v) { const [q, t] = this.W[i], r = Q.rot(q, v); return [r[0] + t[0], r[1] + t[1], r[2] + t[2]]; }
}
function trickQuat(n, u) {
  const e = u * u * (3 - 2 * u), a = TAU * e; if (n === 1) return [Q.ax(1, 0, 0, -a), 'tuck']; if (n === 2) return [Q.ax(1, 0, 0, a), 'tuck']; if (n === 3) return [Q.ax(0, 0, 1, a), 'spin'];
  const l = Math.hypot(.35, 1, .25); return [Q.mul(Q.ax(.35 / l, 1 / l, .25 / l, a), Q.ax(0, 0, 1, a)), 'cork'];
}

// ------------------------------------------------------------------ sound
class Sound {
  constructor(info) { this.info = info; this.songs = {}; this.world = -1; this.want = -1; this.pitch = 1; this.duck = 1; }
  wake() {
    if (this.ctx) { if (this.ctx.state !== 'running') this.ctx.resume().catch(() => {}); return; } const A = window.AudioContext || window.webkitAudioContext; if (!A) return;
    try { this.ctx = new A({ latencyHint: 'interactive' }); } catch (e) { return; }
    const c = this.ctx; this.fxG = c.createGain(); this.muG = c.createGain(); this.fxG.connect(c.destination); this.muG.connect(c.destination); this.volume(); c.resume().catch(() => {});
    this.fetch('sound/fx.mp3').then(b => { this.fx = b; }).catch(() => {}); if (this.want >= 0) this.music(this.want);
  }
  fetch(u) { return fetch(u).then(r => { if (!r.ok) throw new Error(u); return r.arrayBuffer(); }).then(b => new Promise((ok, no) => this.ctx.decodeAudioData(b, ok, no))); }
  volume() { if (!this.ctx) return; const s = G.save.settings; this.fxG.gain.value = s.sfx; this.muG.gain.setTargetAtTime(s.music * .55 * this.duck, this.ctx.currentTime, .08); }
  play(n, vol = 1, pitch = 1, loop = false) {
    const t = this.info.fx[n]; if (!this.fx || !t || this.ctx.state !== 'running') return null; const s = this.ctx.createBufferSource(), g = this.ctx.createGain(); s.buffer = this.fx; s.playbackRate.value = pitch; g.gain.value = vol; s.connect(g); g.connect(this.fxG);
    if (loop) { s.loop = true; s.loopStart = t[0]; s.loopEnd = t[0] + t[1]; s.start(0, t[0]); } else s.start(0, t[0], t[1] + .03); return s;
  }
  async music(w) {
    this.want = w; if (!this.ctx || this.world === w && this.song) return; if (this.song) { this.song.stop(); this.song = null; } this.world = w;
    try { const b = await this.fetch(`sound/world${w + 1}.mp3`); if (this.want !== w || this.song) return; const s = this.song = this.ctx.createBufferSource(), p = this.info.pad; s.buffer = b; s.loop = true; s.loopStart = p; s.loopEnd = p + this.info.music[w]; s.playbackRate.value = this.pitch; s.connect(this.muG); s.start(0, p); } catch (e) { this.world = -1; }
  }
  tune(pitch, duck) { if (pitch !== this.pitch) { this.pitch = pitch; if (this.song) this.song.playbackRate.setTargetAtTime(pitch, this.ctx.currentTime, .06); } if (duck !== this.duck) { this.duck = duck; this.volume(); } }
  grind(on, v) { if (on && !this.gr) this.gr = this.play('grind_loop', .8, 1, true); else if (!on && this.gr) { this.gr.stop(); this.gr = null; } if (this.gr) this.gr.playbackRate.value = .7 + v / 40; }
}

// ------------------------------------------------------------------ progress
const KEY = 'skybreak_save', FRESH = () => ({ version: 1, unlocked: 1, last: 1, best: {}, gems: [], ghosts: {}, jacket: 0, trail: 0, score: {}, settings: { mouse: 1, shake: 1, tilt: 1, fov: 1, sfx: .8, music: .6, big: 1, assist: true, invert: false, quality: 2, ghost: true, all: false } });
function loadSave() { const d = FRESH(); try { const r = JSON.parse(localStorage.getItem(KEY) || '{}'); for (const k in d) if (k !== 'settings' && r[k] !== undefined && typeof r[k] === typeof d[k]) d[k] = r[k]; for (const k in d.settings) if (typeof (r.settings || {})[k] === typeof d.settings[k]) d.settings[k] = r.settings[k]; } catch (e) { /* private mode */ } return d; }
function store(d) { try { localStorage.setItem(KEY, JSON.stringify(d)); } catch (e) { d.ghosts = {}; try { localStorage.setItem(KEY, JSON.stringify(d)); } catch (e2) { /* play on without saving */ } } }
const packGhost = r => { const a = new Int16Array(r.flat()); let s = ''; for (const b of new Uint8Array(a.buffer)) s += String.fromCharCode(b); return btoa(s); };
const readGhost = s => { try { const a = new Int16Array(Uint8Array.from(atob(s), c => c.charCodeAt(0)).buffer), o = []; for (let i = 0; i + 4 < a.length; i += 5) o.push([a[i] / 20, a[i + 1] / 20, a[i + 2] / 20, a[i + 3] / 1000, a[i + 4]]); return o; } catch (e) { return null; } };

class Game {
  constructor(data, runner, sound) {
    this.data = data; this.save = loadSave(); this.r = new Renderer($('c')); this.r.runner(runner); this.rig = new Rig(runner.bones); this.ghostRig = new Rig(runner.bones); this.hand = runner.bones.findIndex(b => b[0] === 'hand.R');
    this.snd = new Sound(sound); this.screen = 'menu'; this.back = 'menu'; this.inp = new S.Inp(); this.input = new Input(this, $('touch'), $('c'));
    Object.assign(this, { yaw: 0, pitch: -.2, roll: 0, tilt: 0, dist: 6, fov: 88, lift: .6, shake: 0, acc: 0, t: 0, flash: 0, flashC: [1, 1, 1], squash: 1, squashV: 0, phase: 0, face: 0, style: null, low: 0, styleN: 0, hangT: 9, landT: 0, side: 0, toastT: 0, pops: [], parts: [], trail: [], frames: 0, slowF: 0, eye: [0, 0, 5], ftime: 16 });
    this.page = Math.floor((Math.min(100, this.save.last) - 1) / 10); this.quality();
    document.addEventListener('visibilitychange', () => { if (document.hidden) { if (this.screen === 'play') this.go('pause'); if (this.snd.ctx) this.snd.ctx.suspend(); store(this.save); } else if (this.snd.ctx) this.snd.ctx.resume(); this.last = performance.now(); });
    addEventListener('beforeunload', e => { store(this.save); if (this.screen === 'play' && this.input.device === 'keys') e.preventDefault(); });
    $('c').addEventListener('webglcontextlost', e => { e.preventDefault(); store(this.save); }); $('c').addEventListener('webglcontextrestored', () => location.reload());
    addEventListener('pointerup', () => this.wake());
    $('menu').addEventListener('click', e => { const b = e.target.closest('button'); if (b && !b.disabled) { this.wake(); this.press(b.dataset.a); } });
    this.load(Math.min(100, this.save.last)); this.go('menu'); this.last = performance.now(); $('load').hidden = true;
    const f = now => { requestAnimationFrame(f); this.frame(now); }; requestAnimationFrame(f);
  }
  wake() { this.snd.wake(); }
  quality() { const q = this.save.settings.quality; this.r.bloom = q > 0; this.r.scale = q === 2 ? 1 : q === 1 ? .8 : .7; if (this.input && this.input.device === 'touch') this.r.scale *= .8; this.auto = this.r.scale; this.r.targets || (this.r.canvas.width = 1); if (!this.r.bloom) this.r.targets = null; }

  // ---------------------------------------------------------------- level
  load(n) {
    const d = this.data.levels[n - 1], style = this.data.worlds[d.world][2], pal = this.pal = S.PALETTES[style], R = this.r; R.freeLevel(); R.sunTurn = n; R.palette(pal, style);
    const lv = this.lv = { ...d, boxes: d.boxes.map(b => new S.Box(...b)), rails: d.rails.map(r => new S.Rail(r.pts, r.seg, r.hang)) };
    const V = this.view = new S.LevelView(), m = new S.MB(), cache = {}, gears = new Set(); Object.assign(V, { lv, style, pal, mats: 'mats', objects: [] }); this.movers = [];
    for (const b of lv.boxes) {
      if (!b.motion && !b.collapse) { S.draw_static(m, b, style); continue; }
      if (b.role === 'gear') { const k = b.x.toFixed(2) + ',' + b.y.toFixed(2); if (gears.has(k)) continue; gears.add(k); }
      const key = [b.role, b.hx.toFixed(3), b.hy.toFixed(3), b.hz.toFixed(3)].join(); this.movers.push({ b, mesh: cache[key] || (cache[key] = R.mesh(S.draw_mover(b, style))), sc: 1 }); V._posts(m, b);
    }
    for (const r of lv.rails) V._rail(m, r);
    for (const a of lv.anchors) { m.ring(a, .75, .13, 'accent', 0, 16); m.ring(a, .75, .13, 'accent', 1.571, 16); m.ball(a, .28, 'trim'); m.box([a[0], a[1], a[2] + 8], [.05, .05, 7.2], 'dark'); }
    this.course = R.mesh(m, 70); const p = new S.MB(); new S.Props(p, lv, style).build(this.save.settings.quality === 0 ? .45 : this.input.device === 'touch' ? .75 : 1); this.props = p.f.length ? R.mesh(p, 70) : null;
    V._beacons(); V._chaser(); for (const o of V.objects) { o.gl = R.mesh(o.mesh); o.lava = o.mesh.mat === 'SB_lava'; }
    this.snd.music(lv.world); this.begin();
  }
  begin() {
    this.w = new S.World(this.lv); this.p = new S.Player(this.w); this.parts = []; this.pops = []; this.rec = []; this.result = null; this.toastT = 0; this.acc = 0; this.chaseYaw = null; this.ghost = this.save.settings.ghost ? readGhost(this.save.ghosts[this.lv.n] || '') : null; this.resetView(); this.cardKey = null;
  }
  resetView() { const p = this.p; this.yaw = this.face = p.yaw; this.pitch = -.2; this.roll = 0; this.dist = 5.6; this.trail = []; this.prev = [p.x, p.y, p.z]; this.input.look = [0, 0]; }
  play(n) { if (this.lv.n !== n) this.load(n); else this.begin(); this.save.last = n; this.go('play'); if (this.input.device === 'touch') this.big(); }
  big() { try { const e = document.documentElement; if (!document.fullscreenElement && e.requestFullscreen) e.requestFullscreen({ navigationUI: 'hide' }).then(() => screen.orientation && screen.orientation.lock && screen.orientation.lock('landscape')).catch(() => {}); } catch (e) { /* iPhone: add to Home Screen instead */ } }

  // ---------------------------------------------------------------- menus
  go(s) {
    this.screen = s; this.input.clear(); const play = s === 'play'; $('hud').hidden = !play; $('menu').hidden = play; this.onDevice(); this.snd.grind(false); this.snd.tune(1, play || s === 'results' || s === 'menu' ? 1 : .55);
    if (play) { this.input.lock(); this.last = performance.now(); try { if (navigator.wakeLock) navigator.wakeLock.request('screen').catch(() => {}); } catch (e) { /* fine */ } } else { if (document.pointerLockElement) document.exitPointerLock(); this.draw(); }
  }
  onDevice() {
    if (!this.input || !this.lv) return; $('touch').hidden = !(this.screen === 'play' && this.input.device === 'touch'); $('touch').style.setProperty('--big', this.save.settings.big); const n = this.lv.n, k = this.input.keys; k.dash.hidden = n < 31; k.grapple.hidden = n < 41; k.slow.hidden = n < 81;
    document.body.classList.toggle('thumbs', this.input.device === 'touch'); $('moves').hidden = this.input.device === 'touch'; this.movesKey = null; this.cardKey = null;
  }
  draw(keep) {
    const m = $('menu'), s = this.save, st = s.settings, b = (a, t, sub, c = '', off) => `<button data-a="${a}" class="${c}" ${off ? 'disabled' : ''}>${t}${sub ? `<small>${sub}</small>` : ''}</button>`, k = a => this.input.label(a), had = keep && document.activeElement && document.activeElement.dataset ? document.activeElement.dataset.a : null;
    m.className = { menu: 'main', pause: 'mid full', results: 'mid full' }[this.screen] || 'full'; const back = b('back', 'BACK', '', 'red');
    const won = Object.keys(s.best).length, name = `${this.lv.n}&ensp;${this.lv.name}`;
    if (this.screen === 'menu') { const c = [0, 0, 0, 0]; for (const n in s.best) { const q = medal(this.data.levels[n - 1].times, s.best[n]); if (q < 4) c[q]++; }
      m.innerHTML = `<h1 class="logo">SKYBREAK</h1><p class="tag">Run. Flip. Fall upwards.</p><div class="col">${b('continue', 'PLAY', `Level ${s.last}: ${this.data.levels[s.last - 1].name}`)}${b('levels', 'LEVEL SELECT', won + ' of 100 finished')}${b('custom', 'RUNNER', s.gems.length + ' shards found')}${b('settings', 'SETTINGS')}${b('controls', 'CONTROLS')}</div><div class="meds foot">${c.map((v, i) => `<span style="color:${MED[i][1]}">${v}</span>`).join('')}</div>`; }
    else if (this.screen === 'pause') m.innerHTML = `<h1 class="sub">PAUSED</h1><p class="tag">${name}</p><div class="col">${b('resume', 'RESUME')}${b('checkpoint', 'RESTART AT CHECKPOINT')}${b('retry', 'RESTART LEVEL')}${b('settings', 'SETTINGS')}${b('levels', 'LEVEL SELECT')}${b('menu', 'MAIN MENU', '', 'red')}</div>`;
    else if (this.screen === 'levels') { const W = this.data.worlds[this.page]; m.innerHTML = `<h1 class="sub">LEVEL SELECT</h1><div class="row tabs">${this.data.worlds.map((_, i) => b('world:' + i, i + 1, '', i === this.page ? 'sel' : '')).join('')}</div><b style="font-size:1.5em">${W[0]}</b><span style="color:var(--cy)">${HINT[this.page](k)}</span><div class="grid">${
      this.data.levels.slice(this.page * 10, this.page * 10 + 10).map(l => { const ok = st.all || l.n <= s.unlocked, t = s.best[l.n], q = t ? medal(l.times, t) : 4; return `<button data-a="level:${l.n}" class="${l.n % 10 ? '' : 'red'}" ${ok ? '' : 'disabled'}><b>${l.n}</b><span>${l.name}</span><em style="color:${q < 4 ? MED[q][1] : 'var(--dim)'}">${t ? clock(t) : ok ? 'gold ' + clock(l.times[1]) : 'locked'}${s.gems.includes(l.n) ? ' ◆' : ''}</em></button>`; }).join('')}</div><div class="row">${back}</div>`; }
    else if (this.screen === 'settings') { const bar = (id, t, lo, hi, f) => `<label>${t}</label><div class="v">${b('dec:' + id, '−')}<i><b style="width:${(st[id] - lo) / (hi - lo) * 100}%"></b></i>${b('inc:' + id, '+')}<span>${f(st[id])}</span></div>`, tog = (id, t, v) => `<label>${t}</label><div class="v">${b('tog:' + id, v)}</div>`, pc = v => Math.round(v * 100) + '%', on = v => v ? 'ON' : 'OFF';
      m.innerHTML = `<h1 class="sub">SETTINGS</h1><div class="set">${bar('mouse', 'Look sensitivity', .2, 3, v => v.toFixed(1) + 'x')}${bar('shake', 'Camera shake', 0, 1.5, pc)}${bar('tilt', 'Camera tilt', 0, 1.5, pc)}${bar('fov', 'Field of view', .8, 1.25, pc)}${bar('sfx', 'Effects volume', 0, 1, pc)}${bar('music', 'Music volume', 0, 1, pc)}${bar('big', 'Touch button size', .7, 1.4, pc)}${tog('assist', 'Camera follows you (touch, gamepad)', on(st.assist))}${tog('invert', 'Invert look up/down', on(st.invert))}${tog('ghost', 'Ghost of best run', on(st.ghost))}${tog('quality', 'Graphics', ['FASTEST', 'BALANCED', 'FULL'][st.quality])}${tog('all', 'Unlock every level', on(st.all))}</div><div class="row">${back}</div>`; }
    else if (this.screen === 'custom') { const row = (key, tab, need) => `<div class="row">${tab.map(([nm, c], i) => { const ok = s.gems.length >= need[i]; return `<button data-a="${key}:${i}" style="--k:${c ? css(c) : 'var(--pk)'};min-width:7.5em${s[key] === i ? `;background:${c ? css(c.map(v => v * .5)) : '#7a2a66'}` : ''}" ${ok ? '' : 'disabled'}>${ok ? nm : need[i] + ' shards'}<small>${s[key] === i ? 'equipped' : '&nbsp;'}</small></button>`; }).join('')}</div>`;
      m.className = ''; m.innerHTML = `<h1 class="sub">RUNNER</h1><p class="tag">Hidden shards unlock colours: ${s.gems.length} of 100 found</p><b>JACKET</b>${row('jacket', S.JACKETS, S.JACKET_NEED)}<b>SCARF AND TRAIL</b>${row('trail', S.TRAILS, S.TRAIL_NEED)}<div class="row">${back}</div>`; }
    else if (this.screen === 'controls') { const T = this.input.device === 'touch', P = !T && this.input.device !== 'keys', R = [[T ? 'LEFT THUMB' : P ? 'LEFT STICK' : 'W A S D', T || P ? 'Move. Push all the way to sprint' : 'Move'], [T ? 'DRAG RIGHT SIDE' : P ? 'RIGHT STICK' : 'MOUSE', 'Look'], ...(T || P ? [] : [['SHIFT', 'Sprint']]),
      [k('jump'), 'Jump, double jump, jump off walls and rails'], [k('slide') + (T || P ? '' : ' or RIGHT CLICK'), 'Slide on the ground, slam in the air (level 61)'], [k('dash'), 'Air dash (level 31), through glowing walls (level 91)'], [k('grapple'), 'Hold to grapple, let go to launch (level 41)'], [k('slow'), 'Slow time (level 81)'], [k('trick'), T ? 'Trick in the air. Each tap is a different one' : 'Front flip, backflip, spin, corkscrew in the air'], [k('restart'), 'Restart at checkpoint'], [k('pause'), 'Pause']];
      m.innerHTML = `<h1 class="sub">CONTROLS</h1><div class="keys">${R.map(r => `<b>${r[0]}</b><span>${r[1]}</span>`).join('')}</div><p class="foot">Vaults, wall runs, climbing and monkey bars grab on by themselves; ${k('jump')} leaps on, ${k('slide')} lets go. Finish a trick before you land.<br>Any controller works, on a phone too. On iPhone, Share then Add to Home Screen gives full screen.</p><div class="row">${back}</div>`; }
    else if (this.screen === 'results') { const r = this.result, q = MED[r.medal]; m.innerHTML = `<h1 class="sub">LEVEL COMPLETE</h1><p class="tag">${name}</p><div class="res">${q ? `<div class="medal" style="color:${q[1]}">${q[0]}</div>` : ''}<div><div class="big">${clock(r.time)}</div><b style="color:${r.isNew ? '#4dff80' : 'var(--dim)'}">${r.isNew ? (r.old == null ? 'NEW BEST' : (r.time - r.old).toFixed(2) + ' NEW BEST') : 'best ' + clock(r.old)}</b><div class="meds">${MED.map((x, i) => `<span style="color:${x[1]}">${clock(this.lv.times[i])}</span>`).join('')}</div>Falls ${r.deaths}&emsp;Best combo x${r.combo}&emsp;Style ${r.score}<br><span style="color:${r.gem ? '#ffd93f' : 'var(--dim)'}">${r.gem ? 'Hidden shard found' : 'Hidden shard: still out there'}</span>${r.unlock ? `<br><b style="color:var(--cy)">${r.unlock}</b>` : ''}</div></div><div class="row">${this.lv.n < 100 ? b('next', 'NEXT LEVEL') : ''}${b('retry', 'RETRY')}${b('levels', 'LEVELS')}${b('menu', 'MENU', '', 'red')}</div>`; }
    const first = (had && m.querySelector(`[data-a="${had}"]:not(:disabled)`)) || m.querySelector('.grid button:not(:disabled)') || m.querySelector('button:not(:disabled)'); if (first) first.focus({ preventScroll: true });
  }
  nav(dx, dy) {
    const B = [...$('menu').querySelectorAll('button:not(:disabled)')], c = document.activeElement; if (!B.length) return; if (!B.includes(c)) { B[0].focus(); return; }
    const f = c.getBoundingClientRect(), a = f.x + f.width / 2, e = f.y + f.height / 2; let best = null; for (const b of B) { if (b === c) continue; const r = b.getBoundingClientRect(), x = r.x + r.width / 2 - a, y = r.y + r.height / 2 - e, al = x * dx + y * dy, off = Math.abs(x * dy) + Math.abs(y * dx); if (al > 4 && (!best || al + off * 2 < best[0])) best = [al + off * 2, b]; }
    if (best) { best[1].focus(); best[1].scrollIntoView({ block: 'nearest' }); this.snd.play('ui'); }
  }
  choose() { const c = document.activeElement; if (c && c.tagName === 'BUTTON' && !c.disabled) this.press(c.dataset.a); else this.nav(0, 1); }
  cancel() { if (this.screen === 'pause') this.go('play'); else if (['levels', 'settings', 'custom', 'controls'].includes(this.screen)) this.press('back'); }
  press(a) {
    this.snd.play('ok'); const [k, v] = a.split(':'), st = this.save.settings;
    if (k === 'continue') this.play(Math.min(100, this.save.last)); else if (['levels', 'settings', 'custom', 'controls'].includes(k)) { if (['menu', 'pause', 'results'].includes(this.screen)) this.back = this.screen; if (k === 'levels') this.page = this.lv.world; this.go(k); }
    else if (k === 'back') { store(this.save); this.go(this.back); } else if (k === 'resume') this.go('play'); else if (k === 'checkpoint') { this.go('play'); this.restart(); } else if (k === 'retry') this.play(this.lv.n); else if (k === 'next') this.play(this.lv.n + 1);
    else if (k === 'menu') { store(this.save); this.begin(); this.go('menu'); } else if (k === 'world') { this.page = +v; this.draw(true); } else if (k === 'level') this.play(+v); else if (k === 'jacket' || k === 'trail') { this.save[k] = +v; this.draw(true); }
    else if (k === 'tog') { if (v === 'quality') { st.quality = (st.quality + 1) % 3; this.quality(); } else st[v] = !st[v]; this.draw(true); }
    else if (k === 'inc' || k === 'dec') { const [lo, hi, d] = { mouse: [.2, 3, .1], shake: [0, 1.5, .25], tilt: [0, 1.5, .25], fov: [.8, 1.25, .05], sfx: [0, 1, .1], music: [0, 1, .1], big: [.7, 1.4, .1] }[v]; st[v] = +clamp(st[v] + (k === 'inc' ? d : -d), lo, hi).toFixed(2); this.snd.volume(); this.draw(true); }
  }
  restart() { const p = this.p; if (p.finished) return; p.spawn(); p.ev('respawn'); }

  // ---------------------------------------------------------------- loop
  frame(now) {
    const raw = (now - this.last) / 1000; this.last = now; const dt = clamp(raw, 0, .1); this.t += dt; this.input.poll(dt); this.frames++;
    if (this.screen === 'play' && raw < .2) { this.ftime += (raw * 1000 - this.ftime) * .03; this.slowF += dt; if (this.slowF > 2.5) { this.slowF = 0; if (this.ftime > 21 && this.r.scale > .42) this.r.scale *= .82; else if (this.ftime > 24 && this.r.bloom) { this.r.bloom = false; this.r.targets = null; } else if (this.ftime < 17.2 && this.r.scale < this.auto * .99 && this.r.bloom) this.r.scale = Math.min(this.auto, this.r.scale * 1.06); } }
    if (this.input.edge.has('pause') && this.screen === 'play') { this.snd.play('ui'); this.go('pause'); }
    if (this.input.edge.has('restart') && this.screen === 'play') { this.input.edge.delete('restart'); this.restart(); }
    const live = this.screen === 'play' || this.screen === 'results'; if (this.screen === 'play') this.look(dt);
    if (live) { this.acc += dt; let n = 0; while (this.acc >= S.DT && n < 6) { this.acc -= S.DT; n++; this.step(); } if (n === 6) this.acc = 0; }
    this.present(live ? dt : this.screen === 'pause' ? 0 : dt, live ? Math.min(1, this.acc / S.DT) : 1);
    this.flash = Math.max(0, this.flash - dt * 3); this.toastT -= dt; this.pops = this.pops.filter(q => (q[2] += dt) < 1.6); if (this.screen === 'play') this.hud(dt); else { $('flash').style.opacity = 0; $('tint').style.opacity = 0; }
  }
  look(dt) {
    const L = this.input.look, st = this.save.settings, p = this.p, k = .0024 * st.mouse; this.yaw -= L[0] * k * p.g; this.pitch = clamp(this.pitch - L[1] * k * (st.invert ? -1 : 1), -1.35, 1.15); this.input.look = [0, 0];
    // thumbs are busy: let the camera swing in behind the runner once the player stops looking around
    if (st.assist && this.input.device !== 'keys' && this.input.idle > .45 && p.speed > 4 && p.dead <= 0) { const r = clamp((this.input.idle - .45) * 1.6, 0, 1) * (p.state === 'rail' || p.state === 'wall' ? 3 : 2), d = wrap(Math.atan2(p.vy, p.vx) - this.yaw); if (Math.abs(d) < 2.4) this.yaw += d * (1 - Math.exp(-r * dt)); this.pitch += (-.22 - this.pitch) * (1 - Math.exp(-.8 * dt)); }
  }
  step() {
    const p = this.p; this.prev = [p.x, p.y, p.z]; if (this.screen === 'results') this.inp.clear(); else if (this.auto_in) this.auto_in(this.inp); else this.input.fill(this.inp, this.yaw, p.g);
    const slow = p.slow_t > 0; p.step(this.inp); if (this.screen === 'play' && p.tick % 4 === 0 && !p.finished && this.rec.length < 9000) this.rec.push([p.x * 20, p.y * 20, (p.z - p.g * p.H) * 20, wrap(this.face) * 1000, p.g * (['air', 'swing', 'dash'].includes(p.state) ? 2 : 1)].map(Math.round));
    if (slow && p.slow_t <= 0) this.snd.play('slowend'); const e = p.events; p.events = []; for (const q of e) this.event(...q);
  }
  say(t, c, s = 1.6) { this.toast = t; this.toastC = c; this.toastT = s; }
  burst(p, n, col, sp, up, size, life, grav = 9, dir = [0, 0, 0]) { if (this.parts.length > 500) return; if (this.input.device === 'touch') n = Math.ceil(n * .6); for (let i = 0; i < n; i++) { const a = rnd(0, TAU), s = sp * rnd(.3, 1); this.parts.push([p[0], p[1], p[2], Math.cos(a) * s + dir[0], Math.sin(a) * s + dir[1], up * rnd(.2, 1) + dir[2], life * rnd(.6, 1), life, size * rnd(.6, 1.3), col, grav]); } }
  event(name, val, x, y, z) {
    const p = this.p, P = this.pal, q = [x, y, z], r = [x, y, z + 1], snd = this.snd, bump = v => { this.shake = Math.max(this.shake, v); };
    this.restyle(name, val);
    const map = { slidejump: ['jump', 1, .85], mantle: ['vault', .8, 1.1], railoff: ['release', .6, 1], fling: ['release', .6, 1.2], barsdrop: ['release', .6, 1.2], bars: ['vault', .9, 1.35], scale: ['wallrun', .8, 1.2], leap: ['wallrun', .8, 1.4], trickstart: ['trick', 1, 1] }[name]; if (map) snd.play(...map); else if (!['land', 'trick', 'combo_lost'].includes(name)) snd.play(name, 1, ['checkpoint', 'gem', 'flow', 'finish'].includes(name) ? 1 : rnd(.96, 1.05));
    if (name === 'jump' || name === 'slidejump') { this.squashV += 3.2; this.burst(q, 6, [.5, .5, .55], 2, .8, .1, .35, 2); } else if (name === 'djump') { this.squashV += 2.5; this.burst(q, 14, P.trim, 3.4, .4, .08, .4, 2); }
    else if (name === 'land') { const f = Math.min(1, val / 9); this.squashV -= 2 + 5 * f; this.landT = val > 2.2 ? .1 + .16 * f : 0; if (val > 3) { bump(.1 * f); this.input.rumble(.3 * f, 60); } this.burst(q, 5 + 12 * f | 0, [.55, .55, .6], 2.2 + 3 * f, .8, .12, .45, 2); snd.play('land', .35 + .65 * f, rnd(.9, 1.1)); }
    else if (name === 'slamhit' || name === 'bounce') { this.squashV += 5; bump(name === 'slamhit' || val > 7 ? .3 : .08); this.input.rumble(.8, 140); this.burst(q, 34, P.accent, 8, 3.5, .12, .6, 10); } else if (name === 'rail') this.burst(q, 12, [1, .8, .3], 4, 3, .05, .4);
    else if (name === 'dash') { bump(.06); this.input.rumble(.4, 80); this.burst(r, 18, P.trim, 2.5, 1.5, .09, .4, 0, [-p.ddx * 7, -p.ddy * 7, 0]); } else if (name === 'bars' || name === 'fling') { this.squashV += 2; this.hangT = 0; if (name === 'bars') this.input.rumble(.25, 50); this.burst([x, y, z + 2.1], 12, P.accent, 2.6, 1.5, .06, .4); } else if (name === 'scale' || name === 'leap') this.burst([x, y, z + .4], 10, [.6, .6, .65], 1.6, 2.2, .08, .4, 4); else if (name === 'wallrun' || name === 'walljump') this.burst([x, y, z + .3], 10, P.trim, 2.5, 2, .07, .4);
    else if (name === 'flip') { this.flash = .35; this.flashC = [.7, .3, 1]; } else if (name === 'slow') { this.flash = .3; this.flashC = [.2, .5, 1]; } else if (name === 'crack') this.burst(q, 10, [.6, .45, .3], 2, 1, .1, .5);
    else if (name === 'clean') { const h = p.hist, l = h[h.length - 1], rep = h.slice(-6, -1).includes(l); this.pops.push([S.TRICKS[l][0] + (rep ? '  repeat' : ''), rep ? '#aab' : '#ffd93f', 0]); this.burst(q, 16, [1, .85, .25], 4, 2.5, .07, .5); }
    else if (name === 'badland') { bump(.22); this.input.rumble(.7, 200); this.pops.push(['BAD LANDING', '#ff6a5a', 0]); } else if (name === 'combo_lost' && val > 1) this.pops.push(['COMBO LOST', '#ff7a66', 0]);
    else if (name === 'flow') { this.say('FLOW STATE', '#ff85ec', 1.2); this.flash = .35; this.flashC = [.4, 1, 1]; } else if (name === 'checkpoint') { this.say('CHECKPOINT', '#4dff9a'); this.burst(r, 40, [.2, 1, .5], 6, 5, .08, .8); this.input.rumble(.25, 90); }
    else if (name === 'gem') { this.say('HIDDEN SHARD', '#ffd93f', 2.2); this.burst(r, 50, [1, .85, .25], 7, 6, .08, 1); } else if (name === 'die') { const f = p.why === 'fall'; this.flash = .8; this.flashC = f ? [0, 0, 0] : [1, .1, .1]; if (!f) bump(.35); this.input.rumble(.9, 220); this.burst(r, 40, S.JACKETS[this.save.jacket][1], 8, 6, .09, .8); }
    else if (name === 'respawn') { this.resetView(); this.dist = 3.5; this.chaseYaw = null; this.burst(q, 24, P.trim, 3, 6, .07, .6, 4); } else if (name === 'finish' && this.screen === 'play') this.finish();
    this.shake = this.save.settings.shake ? Math.min(this.shake, .5) : 0;
  }
  restyle(name, val) {                           // free style: the next vault, twist, flip or roll
    if (name === 'land' && val > 3.2 && this.p.speed > 7) name = 'roll'; const L = S.STYLE[name]; if (L) { const [turn, secs, pose] = L[++this.styleN % L.length]; this.style = { turn, secs, pose, u: 0, name }; }
  }
  finish() {
    const p = this.p, n = this.lv.n, s = this.save, t = Math.round(p.time * 100) / 100, old = s.best[n] === undefined ? null : s.best[n], isNew = old == null || t < old; let msg = ''; if (isNew) { s.best[n] = t; s.ghosts[n] = packGhost(this.rec); }
    const was = s.gems.length; if (p.gem && !s.gems.includes(n)) s.gems.push(n);
    for (const [tab, need, kind] of [[S.JACKETS, S.JACKET_NEED, 'jacket'], [S.TRAILS, S.TRAIL_NEED, 'trail']]) tab.forEach(([nm], i) => { if (was < need[i] && need[i] <= s.gems.length) msg = `New ${kind} unlocked: ${nm}`; });
    if (n === s.unlocked && n < 100) { s.unlocked = n + 1; if (n % 10 === 0) msg = `WORLD ${n / 10 + 1} UNLOCKED: ${this.data.worlds[n / 10][0].toUpperCase()}`; } if (old == null) s.last = Math.min(100, n + 1); s.score[n] = Math.max(p.score, s.score[n] || 0);
    const m = medal(this.lv.times, t); this.result = { time: t, old, isNew, medal: m, deaths: p.deaths, combo: p.best_combo, score: p.score, gem: s.gems.includes(n), unlock: msg }; store(s); if (m < 4) this.snd.play('medal', .8); this.go('results');
  }

  // ---------------------------------------------------------------- picture
  present(dt, a) {
    const p = this.p, w = this.w, st = this.save.settings; let pos = [p.x, p.y, p.z].map((v, i) => mix(this.prev[i], v, a)); if (S.$dist(this.prev, [p.x, p.y, p.z]) > 4) pos = [p.x, p.y, p.z];
    this.roll += ((p.g > 0 ? 0 : Math.PI) - this.roll) * (1 - Math.exp(-9 * dt)); let lean = 0; if (p.state === 'wall' && p.wn) lean = .22 * clamp(p.wn[0] * Math.sin(this.yaw) - p.wn[1] * Math.cos(this.yaw), -1, 1) * p.g; else if (p.state === 'rail') lean = .05 * Math.sin(this.t * 2.5); this.tilt += (lean * st.tilt - this.tilt) * (1 - Math.exp(-8 * dt));
    const show = ['menu', 'custom', 'levels', 'settings', 'controls'].includes(this.screen); if (show) { this.yaw = this.lv.cps[0].yaw + 2.75 + .5 * Math.sin(this.t * .22); this.pitch = -.12; }
    this.runner(dt, pos); const cam = this.camera(dt, pos, show); this.trails(dt, pos);
    const items = [{ mesh: this.course, m: ID, world: true }]; if (this.props) items.push({ mesh: this.props, m: ID, world: true }); this.r.begin(cam); this.moving(items, pos, dt); this.r.scene(items);
    if (p.dead <= 0) this.r.body(this.model, this.rig.out, S.JACKETS[this.save.jacket][1], this.color()); this.drawGhost(dt); this.effects(dt, pos); this.r.fxDraw(); let k = p.dead > 0 ? 0 : clamp((p.speed - 13) / 11, 0, 1); if (p.state === 'dash') k = 1; if (p.flow_t > 0) k = Math.max(k, .45);
    this.r.end(this.screen === 'play' ? k : 0, p.flow_t > 0 ? this.color() : [1, 1, 1]); const pl = this.screen === 'play'; this.snd.grind(p.state === 'rail' && pl, p.rail_v); if (pl) this.snd.tune(p.slow_t > 0 ? .72 : 1, 1);
    this.target = p.can.grapple && this.lv.anchors.length ? p.best_anchor(Math.cos(this.yaw), Math.sin(this.yaw)) : null; this.gap = 99; const c = this.lv.chase; if (c && w.chase_t >= 0) this.gap = c.kind === 'lava' ? (p.feet - w.lava_z()) * 3 : p.prog_s - w.chase_s(); if (this.gap < 12 && pl && st.shake) this.shake = Math.max(this.shake, .05 * (1 - this.gap / 12));
  }
  color() { return S.TRAILS[this.save.trail][1] || hue(this.t); }
  moving(items, pos, dt) {
    const w = this.w, t = this.t, ht = w.ht, near = (c, r) => Math.abs(c[0] - pos[0]) < 130 && Math.abs(c[1] - pos[1]) < 130 && this.r.sees(c, r);
    for (const o of this.movers) {
      const b = o.b, m = b.motion, on = w.solid_now(b); let want = on ? 1 : 0, l = [b.x, b.y, b.z], e = [0, 0, b.yaw], s;
      if (m) { const k = m[0]; if (k === 'blink' && want && m[3] - S.$mod(ht / m[1] + m[2], 1) < .14) want = .86 + .1 * Math.sin(t * 40); if (k !== 'blink' && k !== 'pulse') { const q = b.pose(ht); l = [q[0], q[1], q[2]]; e[2] = Math.atan2(q[4], q[3]); if (k === 'pend') e[0] = m[4] * Math.sin(TAU * (ht / m[2] + m[3])); } }
      if (b.collapse && want && S.$dist !== undefined && Object.prototype.hasOwnProperty.call(w.touched, b.i)) l = [b.x + .05 * Math.sin(t * 60), b.y, b.z - .1 * (ht - w.touched[b.i])];
      if (Math.abs(want - o.sc) > .004) { o.sc += (want - o.sc) * (1 - Math.exp(-(want < o.sc ? 48 : 26) * dt)); if (Math.abs(want - o.sc) < .02) o.sc = want; } if (o.sc < .01) continue; s = o.sc;
      if (b.role === 'jet' && on) s = [1 + .12 * Math.sin(t * 31), 1 + .12 * Math.sin(t * 27), .94 + .06 * Math.sin(t * 43)]; if (near(l, Math.hypot(b.hx, b.hy, b.hz) + 9)) items.push({ mesh: o.mesh, m: mat(Q.eul3(e), l, s) });
    }
    const V = this.view, E = this.eye;
    for (const o of V.objects) {
      if (o === V.chase_obj) { this.chaser(items, o, dt); continue; } let l = o.location, e = o.rotation_euler, over = null;
      if (o === V.gem) { if (this.p.gem || !this.lv.gem) continue; l = [l[0], l[1], this.lv.gem[2] + .15 * Math.sin(t * 2.4)]; e = [0, 0, t * 2]; over = [1, .9, .3]; } else if (o === V.portal2) e = [t * 1.4, 0, this.lv.finish_yaw];
      const k = V.cps.indexOf(o); if (k > 0) { over = k <= this.p.cp ? [.1, 1, .45] : [1, .55, .05]; const x = E[0] - l[0], y = E[1] - l[1]; if (Math.abs(x * Math.cos(e[2]) + y * Math.sin(e[2])) < 1.3 && Math.abs(x) + Math.abs(y) < 14 && Math.abs(E[2] - l[2]) < 9) continue; }
      if (this.r.sees(l, 9)) items.push({ mesh: o.gl, m: mat(Q.eul3(e), l, 1), over });
    }
  }
  chaser(items, o, dt) {
    const w = this.w, c = this.lv.chase; if (o.lava) { items.push({ mesh: o.gl, m: mat([1, 0, 0, 0], [o.location[0], o.location[1], w.lava_z()], 1), lava: true }); return; }
    const s = w.chase_s(), a = w.path_at(Math.max(0, s))[0], b = w.path_at(Math.max(0, s) + 4)[0], yaw = Math.atan2(b[1] - a[1], b[0] - a[0]), back = Math.min(0, s), l = [a[0] + back * Math.cos(yaw), a[1] + back * Math.sin(yaw), a[2]]; if (this.chaseYaw == null) this.chaseYaw = yaw; this.chaseYaw += wrap(yaw - this.chaseYaw) * (1 - Math.exp(-7 * dt));
    let q = Q.ax(0, 0, 1, this.chaseYaw); if (c.kind === 'boulder') { q = Q.mul(Q.ax(0, 0, 1, yaw), Q.ax(0, 1, 0, s / 3.4)); const h = Q.rot(q, [0, 0, 3.4]); l[0] -= 3.4 * Math.cos(yaw) + h[0]; l[1] -= 3.4 * Math.sin(yaw) + h[1]; l[2] += 3.4 - h[2]; } else if (!['train', 'coaster', 'drone'].includes(c.kind)) { q = Q.mul(q, Q.ax(1, 0, 0, .1 * Math.sin(this.t * 5))); l[2] += .5 * Math.sin(this.t * 7); }
    items.push({ mesh: o.gl, m: mat(q, l, 1) });
  }
  runner(dt, pos) {
    const p = this.p, sp = p.speed, st = p.state, res = this.screen === 'results', P = S.POSES; let h = st === 'rail' ? Math.atan2(p.vy, p.vx) : res ? this.face : st === 'scale' ? Math.atan2(-p.wn[1], -p.wn[0]) : sp > .8 ? Math.atan2(p.vy, p.vx) : this.face; const d = wrap(h - this.face); this.face += d * (1 - Math.exp(-15 * dt));
    let pose, rate = 16, flip = null, side = 0; const cyc = this.phase, foot = [pos[0], pos[1], pos[2] - p.g * p.H];
    if (p.trick && st === 'air') { const u = p.trick_t / S.TRICKS[p.trick][2], q = trickQuat(p.trick, Math.min(1, u)); flip = q[0]; pose = u < .82 ? P[q[1]] : P.fall; rate = 20; } else if (res) pose = P.cheer;
    else if (st === 'ground') { if (p.sliding) { pose = P.slide; rate = 22; if (sp > 5 && Math.random() < .7 && dt) this.burst(foot, 1, [1, .75, .3], 1.5, 2 * p.g, .05, .35, 6); } else if (p.stumble > 0) pose = P.stumble; else if (sp < .9) { pose = S.idle_pose(this.t); rate = 10; } else { this.phase += sp * dt / (2.3 + sp * .13); pose = S.run_pose(this.phase, Math.min(1.35, sp / 11)); rate = 30; if (this.landT > 0) pose = P.land; } }
    else if (st === 'wall') { this.phase += sp * dt / 3.7; side = p.wn[0] * Math.sin(this.face) - p.wn[1] * Math.cos(this.face); pose = S.wallrun_pose(this.phase, (side > 0 ? -1 : 1) * p.g); rate = 30; if (Math.random() < .4 && dt) this.burst([pos[0] - p.wn[0] * .35, pos[1] - p.wn[1] * .35, pos[2] - p.g * .8], 1, this.pal.trim, 1, 1.5, .05, .4, 5); }
    else if (st === 'rail') { pose = P.grind; if (dt) this.burst(foot, 2, [1, .8, .35], 2.5, 2.5, .045, .4, 12, [-p.vx * .25, -p.vy * .25, 1]); }
    else if (st === 'bars') { this.phase += Math.abs(p.rail_v) * dt / 3.2; this.hangT += dt; pose = S.bars_pose(this.phase, Math.abs(p.rail_v) / 7); rate = 26; } else if (st === 'scale') { const v = Math.abs(p.vu) + sp; this.phase += v * dt / 2.6; pose = S.scale_pose(this.phase, v / 4); rate = 26; } else { pose = P[{ swing: 'grapple', dash: 'dash', slam: 'slam', climb: 'vault' }[st] || (p.vu > -1.5 ? 'jump' : 'fall')]; rate = ['dash', 'climb', 'slam'].includes(st) ? 24 : 11; }
    if (this.screen !== 'play' && !res && st === 'air') pose = S.idle_pose(this.t); if (this.style) {
      const o = this.style, free = (o.name === 'vault' || o.name === 'roll' ? st === 'ground' || st === 'climb' : st === 'air') && !p.sliding; o.u += dt / o.secs * (free ? 1 : 3);
      if (o.u >= 1 || p.trick || p.dead > 0 || !free && !o.turn) this.style = null; else { if (o.turn) flip = trickQuat(o.turn, o.u)[0]; if (free && o.u < .8) { pose = P[o.pose]; rate = 24; } }
    }
    this.landT -= dt; if ((this.phase * 2 | 0) !== (cyc * 2 | 0)) { this.side ^= 1; this.snd.play('step' + this.side, 1, rnd(.85, 1.15) * (st === 'bars' ? 1.7 : 1)); if (sp > 9 && st !== 'bars') this.burst(foot, 2, [.4, .4, .45], 1, .6, .08, .3, 1); }
    const drag = st !== 'ground' || sp > 1 ? Math.min(1, Math.sqrt(sp * sp + p.vu * p.vu * .5 + .01) / 11) : .08; this.rig.apply({ ...pose, ...S.scarf_pose(this.t, drag, st !== 'ground' ? clamp(-p.vu / 14, -1, 1) : 0, clamp(d * 3, -1, 1)) }, dt || 1e-4, rate, flip);
    this.squashV += (1 - this.squash) * 260 * dt; this.squashV *= Math.exp(-15 * dt); this.squash = clamp(this.squash + this.squashV * dt, .72, 1.25);
    const f = [Math.cos(this.face), Math.sin(this.face), 0], roll = Q.ax(f[0], f[1], 0, this.roll); let ex = [1, 0, 0, 0]; if (st === 'swing' && p.anchor != null) { const A = this.lv.anchors[p.anchor], v = [A[0] - pos[0], A[1] - pos[1], A[2] - pos[2]], l = Math.hypot(...v), u = Q.rot(roll, [0, 0, 1]), c = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]], cl = Math.hypot(...c); if (cl > 1e-6) ex = Q.ax(c[0] / cl, c[1] / cl, c[2] / cl, .75 * Math.atan2(cl, u[0] * v[0] + u[1] * v[1] + u[2] * v[2])); } else if (st === 'wall') ex = Q.ax(f[0], f[1], 0, side > 0 ? .16 : -.16); else if (st === 'bars') ex = Q.ax(f[1], -f[0], 0, Math.exp(-2.6 * this.hangT) * Math.sin(6.5 * this.hangT + .5) + .26 * Math.sin(this.phase * 2 * TAU) * Math.min(1, Math.abs(p.rail_v) / 6));
    const q = Q.mul(ex, Q.mul(roll, Q.ax(0, 0, 1, this.face - Math.PI / 2))), up = Q.rot(q, [0, 0, 1]), w = 1 / Math.sqrt(this.squash), hang = st === 'bars' ? S.HANG : 0, base = pos.map((v, i) => v + (i === 2 ? hang : 0) - up[i] * (p.H + hang)); this.model = mat(q, base, [w, w, this.squash]);
    this.rope = null; if (st === 'swing' && p.anchor != null) { const k = Q.rot(q, this.rig.point(this.hand, [.27, .04, .8])); this.rope = [[base[0] + k[0], base[1] + k[1], base[2] + k[2]], this.lv.anchors[p.anchor]]; }
  }
  camera(dt, pos, show) {
    const p = this.p, st = this.save.settings, c = Math.cos(this.yaw), s = Math.sin(this.yaw), cr = Math.cos(this.roll), sr = Math.sin(this.roll), cp = Math.cos(this.pitch), sp = Math.sin(this.pitch), f = [c, s, 0], right = [s * cr, -c * cr, sr], up = [-s * sr, c * sr, cr], look = f.map((v, i) => v * cp + up[i] * sp), cup = up.map((v, i) => v * cp - f[i] * sp);
    this.lift = Math.min(Math.max(0, this.w.raycast(pos, up, .62, .3) - .02), this.lift + 2.5 * (dt || 1)); const head = pos.map((v, i) => v + up[i] * this.lift), want = show ? 3.7 : 5.4 + Math.min(1.6, Math.max(0, p.speed - 9) * .12) + (p.state === 'swing' || p.state === 'rail' || p.state === 'bars' ? 1 : 0), sh = show && innerWidth > innerHeight ? -1.35 : show ? 0 : .25;
    this.low += ((p.state === 'bars' ? 1 : 0) - this.low) * (1 - Math.exp(-(p.state === 'bars' ? 6 : 1.8) * dt)); const b = look.map((v, i) => -v * want + up[i] * (show ? .1 : .55 - 1.9 * this.low) + right[i] * sh), L = Math.hypot(...b), d = b.map(v => v / L), hit = Math.max(0, this.w.raycast(head, d, L, .28) - .05); this.dist = hit < this.dist ? hit : this.dist + (hit - this.dist) * (1 - Math.exp(-6 * dt)); const eye = head.map((v, i) => v + d[i] * Math.min(this.dist, hit));
    if (this.shake > .001) { const k = this.shake * st.shake * .35, x = Math.sin(this.t * 71) * k, y = Math.sin(this.t * 83 + 1) * k; for (let i = 0; i < 3; i++) eye[i] += right[i] * x + cup[i] * y; this.shake *= Math.exp(-6.5 * dt); }
    const ct = Math.cos(this.tilt), q = Math.sin(this.tilt), R = right.map((v, i) => v * ct + cup[i] * q), U = cup.map((v, i) => v * ct - right[i] * q); this.eye = eye;
    const fov = show ? 70 : 86 + Math.min(16, Math.max(0, p.speed - 9) * 1.5) + (p.flow_t > 0 ? 7 : 0) + (p.state === 'dash' ? 9 : 0) - (p.slow_t > 0 ? 6 : 0); this.fov += (fov - this.fov) * (1 - Math.exp(-7 * dt)); const asp = innerWidth / Math.max(1, innerHeight); let tx = Math.tan(Math.min(130, this.fov * st.fov) * Math.PI / 360), ty = tx / asp; if (ty > .95) { ty = .95; tx = ty * asp; }
    const n = .08, F = 900, A = -(F + n) / (F - n), B = -2 * F * n / (F - n), dt3 = a => a[0] * eye[0] + a[1] * eye[1] + a[2] * eye[2], r0 = dt3(R), u0 = dt3(U), l0 = dt3(look);
    this.cam = { eye, right: R, up: U, look, tan: [tx, ty], pad: [Math.hypot(1, tx), Math.hypot(1, ty)], t: this.t, vp: new Float32Array([R[0] / tx, U[0] / ty, -A * look[0], look[0], R[1] / tx, U[1] / ty, -A * look[1], look[1], R[2] / tx, U[2] / ty, -A * look[2], look[2], -r0 / tx, -u0 / ty, A * l0 + B, -l0]) }; return this.cam;
  }
  trails(dt, pos) { if (!dt) return; const p = this.p, flow = p.flow_t > 0; let c = this.color(); if (flow) { c = c.map(v => Math.min(1, v + .25)); if (Math.random() < .6) this.burst(pos, 1, c, 1.2, 1, .06, .5, -1); } this.trail.push([[pos[0], pos[1], pos[2] + .25 * p.g], c, flow ? .34 : .15 * clamp((p.speed - 10) / 8, 0, 1), this.t]); while (this.trail.length && this.t - this.trail[0][3] > .55) this.trail.shift(); }
  effects(dt, pos) {
    const R = this.r, c = this.cam, p = this.p, r = c.right, u = c.up, add = (a, b, k, d, l) => [a[0] + b[0] * k + d[0] * l, a[1] + b[1] * k + d[1] * l, a[2] + b[2] * k + d[2] * l];
    if (p.dead <= 0) { const ray = this.w.raycast(pos, [0, 0, -p.g], 26, 0); if (ray < 26) { const k = Math.max(0, ray - p.H) / 26, z = pos[2] - p.g * (ray - .035), s = .42 + .5 * k, m = [pos[0], pos[1], z], A = [0, 0, 0, .75 - .45 * k], B = [0, 0, 0, 0]; for (let i = 0; i < 14; i++) { const a = TAU * i / 14, b = TAU * (i + 1) / 14; R.tri(m, [m[0] + s * Math.cos(a), m[1] + s * Math.sin(a), z], [m[0] + s * Math.cos(b), m[1] + s * Math.sin(b), z], A, B, B); } } }
    this.parts = this.parts.filter(q => (q[6] -= dt) > 0); for (const q of this.parts) { q[0] += q[3] * dt; q[1] += q[4] * dt; q[2] += q[5] * dt; q[5] -= q[10] * dt; const k = q[6] / q[7], s = q[8] * (.4 + .6 * k); R.quad(add(q, r, -s, u, -s), add(q, r, s, u, -s), add(q, r, s, u, s), add(q, r, -s, u, s), [...q[9], k]); }
    const T = this.trail, n = T.length; for (let k = 1; k < n; k++) { const [a, ca, wa] = T[k - 1], [b, cb, wb] = T[k], x = (k - 1) / n * Math.min(1, (n - k) / 7), y = k / n * Math.min(1, (n - 1 - k) / 7), d = [b[0] - a[0], b[1] - a[1], b[2] - a[2]], e = [c.eye[0] - b[0], c.eye[1] - b[1], c.eye[2] - b[2]], s = [d[1] * e[2] - d[2] * e[1], d[2] * e[0] - d[0] * e[2], d[0] * e[1] - d[1] * e[0]], l = Math.hypot(...s); if (l < 1e-5 || wb <= 0) continue; const Z = [0, 0, 0]; R.quad(add(a, s, -wa * x / l, Z, 0), add(a, s, wa * x / l, Z, 0), add(b, s, wb * y / l, Z, 0), add(b, s, -wb * y / l, Z, 0), [...ca, .55 * x], [...ca, .55 * x], [...cb, .55 * y], [...cb, .55 * y]); }
    if (this.rope) { const [a, b] = this.rope, Z = [0, 0, 0]; for (const [w, k] of [[.09, .35], [.03, 1]]) R.quad(add(a, r, -w, Z, 0), add(a, r, w, Z, 0), add(b, r, w, Z, 0), add(b, r, -w, Z, 0), [...this.pal.accent, k]); }
  }
  drawGhost(dt) {
    const d = this.ghost, i = this.p.time * 15, k = i | 0; if (!d || this.screen !== 'play' || k + 1 >= d.length) return; const a = d[k], b = d[k + 1], u = i - k, l = [0, 1, 2].map(e => S.$dist(a.slice(0, 3), b.slice(0, 3)) < 6 ? mix(a[e], b[e], u) : a[e]); if (S.$dist(l, [this.p.x, this.p.y, this.p.z]) < 2.2) return;
    const g = Math.sign(a[4]), air = Math.abs(a[4]) === 2; this.ghostRig.apply({ ...(air ? S.POSES.jump : S.run_pose(this.t * 2.7, 1)), ...S.scarf_pose(this.t, .9) }, dt || 1e-4, 18); this.r.body(mat(Q.mul(Q.ax(0, 0, 1, a[3] - Math.PI / 2), Q.ax(0, 1, 0, g > 0 ? 0 : Math.PI)), l, 1), this.ghostRig.out, [1, 1, 1], [1, 1, 1], .3);
  }
  // ---------------------------------------------------------------- HUD
  hud() {
    const p = this.p, lv = this.lv, set = (id, v) => { const e = $(id); if (e._v !== v) { e._v = v; e.textContent = v; } }; set('time', clock(p.time)); const m = medal(lv.times, p.time); set('pace', m < 4 ? clock(lv.times[m]) : ''); $('pace').style.color = m < 4 ? MED[m][1] : 'transparent'; set('lvl', `${lv.n}  ${lv.name}`);
    const cp = $('cp'); cp.firstChild.textContent = `CHECKPOINT ${p.cp}/${lv.cps.length - 1}`; cp.lastChild.className = p.gem || this.save.gems.includes(lv.n) ? 'got' : ''; const f = Math.min(1, p.pace / 22.5); $('g1').style.strokeDasharray = `${75 * f} 100`; $('g1').style.stroke = p.flow_t > 0 ? '#ff4d9a' : '#59f2ff'; $('g2').style.strokeDasharray = `${75 * p.mom} 100`; $('spd').firstChild.textContent = Math.round(p.pace * 3.6);
    $('flow').firstChild.style.width = 100 * (p.flow_t > 0 ? Math.min(1, p.flow_t / 7) : p.flow) + '%'; set('fs', p.flow_t > 0 ? 'FLOW STATE' : ''); if (p.flow_t > 0) $('fs').style.color = css(hue(this.t)); const cb = p.combo ? `<b>x${p.combo}</b>COMBO ${p.score}` : ''; if ($('combo')._v !== cb) { $('combo')._v = cb; $('combo').innerHTML = cb; } $('combo').style.opacity = Math.min(1, p.combo_t);
    const pop = this.pops.slice(-5).map(q => `<div style="color:${q[1]};opacity:${(1 - q[2] / 1.6).toFixed(1)}">${q[0]}</div>`).join(''); if ($('pop')._v !== pop) { $('pop')._v = pop; $('pop').innerHTML = pop; }
    const n = lv.n, L = a => this.input.label(a), rd = { jump: p.djump > 0, slide: true, dash: p.dashes > 0, grapple: this.target != null || p.state === 'swing', slow: p.slow_cd <= 0 }, mv = [['jump', 'JUMP', 1], ['slide', n < 61 ? 'SLIDE' : 'SLIDE / SLAM', 1], ['dash', 'DASH', 31], ['grapple', 'GRAPPLE', 41], ['slow', 'SLOW', 81]].filter(q => n >= q[2]);
    if (this.input.device === 'touch') { for (const a of ['dash', 'grapple', 'slow']) this.input.keys[a].classList.toggle('off', !rd[a]); set2(this.input.keys.slide, n >= 61 && p.state === 'air' ? 'SLAM' : 'SLIDE'); } else { const h = mv.map(q => `<div class="${rd[q[0]] ? '' : 'off'}">${L(q[0])}<small>${q[1]}</small></div>`).join(''); if (this.movesKey !== h) { this.movesKey = h; $('moves').innerHTML = h; } }
    const a = p.deaths === 0 ? clamp((9.5 - p.time) * 1.2, 0, 1) : 0, card = $('card'); card.style.opacity = a; if (a > 0 && !this.cardKey) { this.cardKey = 1; card.innerHTML = `<h1>${lv.name.toUpperCase()}</h1><p>${lv.gimmick}</p>${(n - 1) % 10 < 3 ? `<p class="hint">${HINT[lv.world](L)}</p>` : ''}${lv.chase ? '<p class="run">DO NOT STOP</p>' : ''}`; }
    const to = $('toast'); to.style.opacity = clamp(this.toastT * 2, 0, 1); if (this.toastT > 0) { set('toast', this.toast); to.style.color = this.toastC; } $('flash').style.opacity = this.flash * .5; $('flash').style.background = css(this.flashC);
    const ti = $('tint'), danger = lv.chase && this.gap < 26 ? .8 * (1 - Math.max(0, this.gap) / 26) * (.7 + .3 * Math.sin(this.t * 11)) : 0, sl = p.slow_t > 0 ? .7 * Math.min(1, p.slow_t * 2) : 0; ti.style.opacity = Math.max(danger, sl); ti.style.setProperty('--c', danger > sl ? css(this.pal.hazard) : '#2a8cff');
    const hk = $('hook'); let q = null; if (this.target != null && p.state !== 'swing') { const A = lv.anchors[this.target], c = this.cam, v = A.map((x, i) => x - c.eye[i]), d = (k, z) => k[0] * z[0] + k[1] * z[1] + k[2] * z[2], z = d(c.look, v); if (z > .1) q = [(d(c.right, v) / z / c.tan[0] + 1) * 50, (1 - d(c.up, v) / z / c.tan[1]) * 50]; } hk.hidden = !q; if (q) { hk.style.left = q[0] + '%'; hk.style.top = q[1] + '%'; set('hook', this.input.device === 'touch' ? '' : L('grapple')); }
  }
}
const set2 = (e, v) => { if (e.textContent !== v) e.textContent = v; }, ID = mat([1, 0, 0, 0], [0, 0, 0], 1);
let G; const get = u => fetch(u).then(r => { if (!r.ok) throw new Error(`${u}: ${r.status}`); return r.json(); });
Promise.all([get('levels.json'), get('runner.json'), get('sound.json')]).then(a => { G = Object.create(Game.prototype); window.SKYBREAK = G = new Game(...a); }).catch(e => { console.error(e); const l = $('load'); l.hidden = false; l.textContent = /WebGL/.test(e.message) ? 'SKYBREAK needs WebGL 2. Please update this browser, or try another one.' : location.protocol === 'file:' ? 'Open SKYBREAK through a web address, not as a file. See the README.' : 'SKYBREAK could not load. Check the connection and reload.'; });
if ('serviceWorker' in navigator && location.protocol === 'https:') navigator.serviceWorker.register('sw.js').catch(() => {});
