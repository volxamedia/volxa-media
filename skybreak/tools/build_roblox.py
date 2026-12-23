"""Builds the Roblox version from the same source as the Blender game.

    python tools/build_roblox.py       writes roblox/gen/*.luau and roblox/SKYBREAK.rbxl  (needs `lune`)

roblox/src/ is written by hand; roblox/gen/ (movement, level art, poses, level data) comes from here.
"""
import ast
import json
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_web as W                               # noqa: E402
import levels                                       # noqa: E402
from py2luau import Luau, RUNTIME                   # noqa: E402

ROOT = os.path.join(W.ROOT, 'roblox')
GEN = os.path.join(ROOT, 'gen')


def names(nodes):
    return [n.name for n in nodes if hasattr(n, 'name')] + \
        [t.id for n in nodes if isinstance(n, ast.Assign) for t in ast.walk(n.targets[0]) if isinstance(t, ast.Name)]


def module(lu, ns, extra=()):
    return RUNTIME + '\n'.join(lu.out) + '\nreturn {%s}\n' % ', '.join('%s = %s' % (n, n) for n in list(ns) + list(extra))


def sim():
    lu = Luau()
    nodes = [n for n in W.tree('physics') if isinstance(n, (ast.Assign, ast.ClassDef, ast.FunctionDef))]
    lu.module(nodes, {'Player': ('snapshot', 'restore')})
    return boosts(module(lu, names(nodes))), lu


def boosts(text):
    """Hooks for the shop, in the Roblox build only: sm = speed, jm = jump strength, extra = more air jumps, own = a placed
    checkpoint, here = where a shield puts you, guard = asked before every death. With none set, every number stays the same."""
    top, rest = text.split('Player.__index = Player\n')
    body, end = rest.split('\nreturn {clamp')

    def put(a, b, n=1):
        nonlocal body
        assert body.count(a) == n, (a, body.count(a))
        body = body.replace(a, b)

    for c, m in (('MAX_SPEED', 'sm'), ('GROUND_ACC', 'sm'), ('AIR_ACC', 'sm'), ('GROUND_FRIC', 'sm'), ('DASH_V', 'sm'), ('SCALE_V', 'sm'), ('SCALE_RUN', 'sm'),
                 ('SCALE_SIDE', 'sm'), ('JUMP_V', 'jm'), ('DJUMP_V', 'jm'), ('SLIDEJUMP_V', 'jm'), ('WALLRUN_JUMP_V', 'jm'), ('WALLJUMP_V', 'jm'),
                 ('RAIL_JUMP_V', 'jm'), ('BARS_JUMP_V', 'jm'), ('FLING_V', 'jm'), ('LEAP_V', 'jm')):
        body, n = re.subn(r'\b%s\b' % c, '(%s * self.%s)' % (c, m), body)
        assert n, c
    speed = '(((if _T(sprint) then SPRINT else WALK) + (self.mom * MOM_SPEED)) + (if (self.flow_t > 0) then FLOW_SPEED else 0.0))'
    put(speed, '(%s * self.sm)' % speed)
    # rails and bars keep their own speed; the boost scales how far it carries
    put('self.rail_v = clamp(v, RAIL_MIN, RAIL_MAX)', 'self.rail_v = clamp((v / self.sm), RAIL_MIN, RAIL_MAX)')
    put('clamp(((self.vx * d[1]) + (self.vy * d[2])), (-BARS_MAX), BARS_MAX)', 'clamp((((self.vx * d[1]) + (self.vy * d[2])) / self.sm), (-BARS_MAX), BARS_MAX)')
    put('self.rail_s += (self.rail_v * DT)', 'self.rail_s += ((self.rail_v * self.sm) * DT)', 2)
    put('(d[1] * self.rail_v), (d[2] * self.rail_v)', '((d[1] * self.rail_v) * self.sm), ((d[2] * self.rail_v) * self.sm)', 2)
    put('((d[3] * self.rail_v) * self.g)', '(((d[3] * self.rail_v) * self.g) * self.sm)')
    put('math.max((self.pre_dash + 1.5), 13.0)', 'math.max((self.pre_dash + 1.5), (13.0 * self.sm))')
    put('((-nx) * 10.0), ((-ny) * 10.0)', '((-nx) * (10.0 * self.sm)), ((-ny) * (10.0 * self.sm))')
    put('((inp.wx * 13) * DT)', '((inp.wx * (13 * self.sm)) * DT)')
    put('((inp.wy * 13) * DT)', '((inp.wy * (13 * self.sm)) * DT)')
    put('(math.max(self.vu, 0.0) + 6.0)', '(math.max(self.vu, 0.0) + (6.0 * self.jm))')
    put('(math.max((self.vu * 1.05), 0.0) + 4.5)', '(math.max((self.vu * 1.05), 0.0) + (4.5 * self.jm))')
    put('self.vu = math.sqrt(((2 * G) * height))', 'self.vu = (self.jm * math.sqrt(((2 * G) * height)))', 2)
    put('(_max(zs) + 32)', '(_max(zs) + ((32 * self.jm) * self.jm))')
    put('self.djump = 1;', 'self.djump = (1 + self.extra);', 2)
    put('(self.djump == 0)', '(self.djump < (1 + self.extra))')
    put('c = self.w.cps[self.cp + 1];', 'c = (self.here or (self.own and self.own.cp == self.cp and self.own) or self.w.cps[self.cp + 1]);')
    put('((c["pos"][3] + HALF) + 0.02)', '((c["pos"][3] + ((c["g"] or 1) * HALF)) + ((c["g"] or 1) * 0.02))')
    put('self.g = 1;', 'self.g = (c["g"] or 1);')
    put('"stumble"}', '"stumble", "safe_t"}')
    put('if ((self.dead <= 0) and (not _T(self.finished))) then', 'if ((self.dead <= 0) and (not _T(self.finished)) and (not (self.guard and self:guard(why)))) then')
    put('if (not _T(self.w:solid_now(b))) then\n\t\tdo return false end;', 'if ((self.safe_t > 0) or (not _T(self.w:solid_now(b)))) then\n\t\tdo return false end;')
    # character stats: ag = turns, vaults and climbs, wt = wall run time, sk = moves learned, ice = grip lost
    for c in ('GROUND_ACC', 'AIR_ACC', 'SCALE_V', 'SCALE_RUN', 'SCALE_SIDE'):
        body = body.replace('(%s * self.sm)' % c, '((%s * self.sm) * self.ag)' % c)
    put('((GROUND_ACC * self.sm) * self.ag)', '(((GROUND_ACC * self.sm) * self.ag) * self.grip)')
    put('((GROUND_FRIC * self.sm) * DT)', '(((GROUND_FRIC * self.sm) * self.grip) * DT)')
    put('(DT / CLIMB_T)', '((DT / CLIMB_T) * self.ag)')
    put('(self.wall_t > WALL_MAX_T)', '(self.wall_t > (WALL_MAX_T * self.wt))')
    put('(self.wall_t < WALL_T)', '(self.wall_t < (WALL_T * self.wt))')
    put('self.slide_t = SLIDE_T;', 'self.slide_t = (SLIDE_T * (if self.sk.longslide then 1.4 else 1));')
    put('sp = math.min((sp + 0.8), (MAX_SPEED * self.sm));', 'sp = math.min((sp + (if self.sk.kong then 1.6 else 0.8)), (MAX_SPEED * self.sm));')
    put('self:ev((if _T(was_ground) then "vault" else "mantle"));', 'self.vt, self.vsp = top, sp;\n\tself:ev((if _T(was_ground) then "vault" else "mantle"));')
    put('self.last_wall_t = 0.45;', 'self.last_wall_t = 0.45;\n\tif self.sk.doublewall and self.wall and self.dbl ~= self.wall.i then self.dbl = self.wall.i self.last_wall_t = 0 end')
    put('self.last_wall = (-1);\n\tif _T(fresh) then', 'self.last_wall = (-1);\n\tself.dbl, self.tt = nil, nil;\n\tif _T(fresh) then')
    put('along = math.min((along + 0.5), (MAX_SPEED * self.sm));', 'along = math.min(((along + 0.5) * (if self.sk.wallflip then 1.06 else 1)), (MAX_SPEED * self.sm));')
    put('b = (math.min((sp + FLING_BOOST), (MAX_SPEED * self.sm)) / sp);', 'b = (math.min(((sp + FLING_BOOST) * (if self.sk.barswing then 1.1 else 1)), (MAX_SPEED * self.sm)) / sp);')
    put('(BARS_JUMP_V * self.jm)', '((BARS_JUMP_V * self.jm) * (if self.sk.barlaunch then 1.08 else 1))')
    put('sp = math.max(self:speed(), 6.0);\n\t\t\t\tself.vx = ((self.vx * 0.35)', 'sp = (math.max(self:speed(), 6.0) * (if self.sk.corkscrew then 1.06 else 1));\n\t\t\t\tself.vx = ((self.vx * 0.35)')
    put('self:ev("land", math.max(0.0, fall));', 'if self.sk.roll and fall > 3.5 and self:speed() > 5 and self:speed() < (12 * self.sm) then self.vx *= 1.08 self.vy *= 1.08 self:chain(0.1) end\n\t\t\tself:ev("land", math.max(0.0, fall));')
    put('if _T(side) then\n\t\t\tnx, ny, top, impact, b = unpack(side);', '''if _T(side) then
\t\t\tnx, ny, top, impact, b = unpack(side);
\t\t\tif self.sk.tictac and self.buf > 0 and self.state == "air" and not self.tt and not b.run and top > CLIMB and b.kind ~= "climb" then
\t\t\t\tself.tt, self.buf, self.vu, self.jumped = true, 0, math.max(self.vu, (9 * self.jm)), true;
\t\t\t\tself.vx += (nx * 6); self.vy += (ny * 6);
\t\t\t\tself:chain(0.1); self:ev("walljump");
\t\t\t\tdo return end;
\t\t\tend''')
    return top + 'Player.__index = Player\nPlayer.sm, Player.jm, Player.extra, Player.safe_t, Player.ag, Player.wt, Player.grip, Player.sk = 1, 1, 0, 0, 1, 1, 1, {}\n' + body + '\nreturn {clamp' + end


def art(base):
    lu = Luau(base.props)
    lu.sigs.update(base.sigs)
    lu.classes |= base.classes
    lu.scan(W.pick('art', ['MB', '_platform']))
    lu.classes.discard('MB')
    lu.put(0, 'local P = require(script.Parent.Sim)')
    lu.put(0, 'local Parts = require(script.Parent.Parts)')
    lu.put(0, 'local S = setmetatable({}, {__index = function(_, k) return k end})      -- material slots go by name here')
    lu.put(0, 'local MB, _platform = Parts.new, Parts.platform')
    lu.module(W.pick('art', ['PALETTES', 'SHORTCUT']))
    want = ['_local', '_struts', 'draw_static', 'draw_mover', 'LevelView', 'Props']
    lu.module(W.pick('art', want), {'LevelView': ('__init__', 'obj', '_lights', 'update', '_beacons', '_chaser')})
    return module(lu, ['PALETTES', 'SHORTCUT', 'draw_static', 'draw_mover', 'LevelView', 'Props', '_Random'])


def poses():
    lu = Luau()
    want = ['JACKETS', 'TRAILS', 'SCARF', '_sym', 'run_pose', 'idle_pose', 'POSES', 'wallrun_pose', 'scale_pose', 'bars_pose', 'STYLE', 'scarf_pose']
    bones = [n for n in W.tree('character') if isinstance(n, (ast.Assign, ast.For))][3:7]
    lu.module(W.pick('character', want))
    lu.module(W.pick('game', ['JACKET_NEED', 'TRAIL_NEED']))
    ns = {'math': __import__('math')}               # the bone table is plain data: evaluate it here
    exec(compile(ast.Module([n for n in bones if 'BONES' in ast.dump(n) or 'SCARF' in ast.dump(n)], []), 'bones', 'exec'), ns)
    b = ns['BONES']
    idx = {q[0]: i + 1 for i, q in enumerate(b)}
    lu.put(0, 'local BONES = {%s}' % ', '.join('{"%s", Vector3.new(%.4f, %.4f, %.4f), %d}' % (q[0], *q[1], idx.get(q[3], 0)) for q in b))
    text = module(lu, want + ['JACKET_NEED', 'TRAIL_NEED', 'BONES'])
    assert text.count('out[k + 1] = v') == 1        # _sym copies by bone name, not by position
    return text.replace('out[k + 1] = v', 'out[k] = v')


def dense(v):
    """Luau tables cannot hold null, so 'nothing' is false."""
    return [dense(x) for x in v] if isinstance(v, list) else {k: dense(x) for k, x in v.items()} if isinstance(v, dict) else False if v is None else v


def audio():
    """All ten music loops in one file, so the whole game needs just two uploads. Returns where everything starts."""
    snd, src = json.load(open(os.path.join(W.WEB, 'sound.json'))), os.path.join(W.WEB, 'sound')
    out, at, pad, regions = os.path.join(ROOT, 'audio'), 0.0, snd['pad'], []
    os.makedirs(out, exist_ok=True)
    for d in snd['music']:
        regions.append([round(at + pad, 4), d])
        at += d + 2 * pad
    if not os.path.exists(os.path.join(out, 'music.ogg')):
        run = lambda *a: subprocess.run(['ffmpeg', '-v', 'error', '-y', *a], check=True)
        cmd, mix = [], ''
        for i, d in enumerate(snd['music']):
            cmd += ['-i', os.path.join(src, 'world%d.mp3' % (i + 1))]
            mix += '[%d]atrim=0:%.5f,apad=whole_dur=%.5f,asetpts=N/SR/TB[a%d];' % (i, d + 2 * pad, d + 2 * pad, i)
        run(*cmd, '-filter_complex', mix + ''.join('[a%d]' % i for i in range(10)) + 'concat=n=10:v=0:a=1', '-c:a', 'libvorbis', '-q:a', '4', os.path.join(out, 'music.ogg'))
        run('-i', os.path.join(src, 'fx.mp3'), '-c:a', 'libvorbis', '-q:a', '5', os.path.join(out, 'effects.ogg'))
    return '-- Generated by tools/build_roblox.py. Do not edit.\nreturn [==[%s]==]\n' % json.dumps(dict(fx=snd['fx'], music=regions), separators=(',', ':'))


# levels 1 to 70 happen in ordinary places here, so names that spoke of crystals and lava change with them
TITLES = {0: 'City Rooftops', 1: 'Rail Yard Rush', 2: 'Red Rock Canyon', 3: 'Factory District', 5: 'Theme Park', 6: 'The Foundry'}
NAMES = {9: ('Market District', None), 21: ('Sandstone Steps', None), 22: ('Slot Canyon', None), 23: ('Boulder Gallery', None), 25: ('Mesa Causeway', 'Narrow rock beams above the canyon'),
         27: ("Eagle's Ascent", None), 28: ('Box Canyon', None), 61: ('Oil Drums', None), 62: ('Spark Hop', None), 63: ('Fire Drill', 'Burners fire on the beat, molten steel rises off it'),
         64: ('Slag Pit', None), 65: ('Crucible Rim', 'Circling the furnace by rail'), 67: ('Smokestack Stairs', None), 69: ('Cinder Walk', None),
         70: ('Meltdown', 'ESCAPE: outclimb the molten steel as the furnace blows'), 71: (None, 'The lights come on: gravity pads flip you to the ceiling')}


def write(name, text):
    os.makedirs(GEN, exist_ok=True)
    with open(os.path.join(GEN, name + '.luau'), 'w') as f:
        f.write(text)
    print('%-10s %5d KB' % (name, len(text) // 1024))


if __name__ == '__main__':
    text, lu = sim()
    write('Sim', text)
    write('Art', art(lu))
    write('Poses', poses())
    write('AudioInfo', audio())
    with open(os.path.join(ROOT, 'levels_hard.json')) as f:      # from tools/harden.py
        data = dense(json.load(f))
    for w, t in TITLES.items():
        data['worlds'][w][0] = t
    for n, (name, gimmick) in NAMES.items():
        d = data['levels'][n - 1]
        d['name'], d['gimmick'] = name or d['name'], gimmick or d['gimmick']
    for w in range(10):                             # one script per world keeps each under Studio's limit
        js = json.dumps(data['levels'][w * 10:w * 10 + 10], separators=(',', ':'))
        assert len(js) < 199000 and ']==]' not in js
        write('World%d' % (w + 1), '-- Generated by tools/build_roblox.py. Do not edit.\nreturn [==[%s]==]\n' % js)
    keep = [dict(n=d['n'], name=d['name'], gimmick=d['gimmick'], times=d['times'], cps=len(d['cps'])) for d in data['levels']]
    write('Index', '-- Generated by tools/build_roblox.py. Do not edit.\nreturn [==[%s]==]\n' % json.dumps(
        dict(worlds=data['worlds'], levels=keep), separators=(',', ':')))
    if '--gen' not in sys.argv:
        sys.exit(subprocess.run(['lune', 'run', os.path.join(ROOT, 'pack.luau')], cwd=ROOT).returncode)
