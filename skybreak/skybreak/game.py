"""The game itself: modal operator, 60 Hz loop, camera, animation, menus and progress."""
import base64
import math
import random
import struct
import time
import traceback
import zlib
import bpy
from mathutils import Matrix, Quaternion, Vector
from . import physics as P, levels as LV, art, character as C, fx, hud, audio, save, bot

JACKET_NEED = (0, 5, 12, 20, 32, 48, 68, 100)
TRAIL_NEED = (0, 3, 8, 16, 26, 40, 58, 84)
GAME = None                     # the running session, if any


class Viewport:
    """Remembers every setting we touch and puts all of it back."""

    def __init__(self, area):
        self.area = area
        self.space = sp = area.spaces.active
        self.rv = rv = sp.region_3d
        sc = bpy.context.scene
        self.saved = []
        for ob, names in (
                (sp, ('show_gizmo', 'show_region_header', 'show_region_toolbar', 'show_region_ui', 'show_region_tool_header',
                      'show_region_asset_shelf', 'lens', 'clip_start', 'clip_end', 'lock_camera')),
                (sp.overlay, ('show_overlays',)),
                (sp.shading, ('type', 'use_scene_lights', 'use_scene_world', 'use_scene_lights_render',
                              'use_scene_world_render', 'use_compositor')),
                (sc.render, ('engine', 'use_high_quality_normals')),
                (sc.view_settings, ('view_transform', 'look', 'exposure', 'gamma')),
                (sc.eevee, ('taa_samples', 'use_taa_reprojection', 'use_bloom', 'bloom_intensity', 'bloom_threshold',
                            'bloom_radius', 'use_gtao', 'use_ssr', 'use_soft_shadows', 'shadow_cascade_size',
                            'use_shadows', 'use_raytracing', 'shadow_ray_count', 'shadow_step_count')),
                (rv, ('view_perspective', 'view_location', 'view_rotation', 'view_distance'))):
            for n in names:
                if hasattr(ob, n):
                    v = getattr(ob, n)
                    self.saved.append((ob, n, v.copy() if hasattr(v, 'copy') else v))
        self.world = sc.world

    @staticmethod
    def put(ob, n, v):
        try:
            setattr(ob, n, v)
        except (AttributeError, TypeError, ValueError):
            pass                # this Blender version has no such setting

    def prepare(self, quality):
        sp, sc = self.space, bpy.context.scene
        for n in ('show_gizmo', 'show_region_header', 'show_region_toolbar', 'show_region_ui', 'show_region_tool_header',
                  'show_region_asset_shelf', 'lock_camera'):
            if hasattr(sp, n):
                self.put(sp, n, False)
        self.put(sp.overlay, 'show_overlays', False)
        self.put(sc.render, 'engine', art.eevee_id())
        self.put(sc.view_settings, 'view_transform', 'Standard')
        self.put(sc.view_settings, 'look', 'None')
        self.put(sc.view_settings, 'exposure', 0.0)
        self.put(sc.view_settings, 'gamma', 1.0)
        self.put(sp.shading, 'type', 'RENDERED')
        self.put(sp, 'clip_start', .08)
        self.put(sp, 'clip_end', 900.0)
        self.put(self.rv, 'view_perspective', 'PERSP')
        self.quality(quality)

    def quality(self, q):
        sc = bpy.context.scene
        e = sc.eevee
        self.put(e, 'taa_samples', 1)
        self.put(e, 'use_taa_reprojection', False)
        for n, v in (('use_bloom', q >= 1), ('bloom_intensity', .06), ('bloom_threshold', 1.0), ('bloom_radius', 5.5),
                     ('use_gtao', False), ('use_ssr', False), ('use_soft_shadows', False), ('shadow_cascade_size', '2048'),
                     ('use_shadows', q >= 2), ('use_raytracing', False), ('shadow_ray_count', 1), ('shadow_step_count', 2)):
            if hasattr(e, n):
                self.put(e, n, v)
        if not hasattr(e, 'use_bloom'):          # 4.2 and later: glow comes from the compositor
            glow_nodes(sc, q >= 2)
            self.put(self.space.shading, 'use_compositor', 'ALWAYS' if q >= 2 else 'DISABLED')

    def restore(self):
        for ob, n, v in self.saved:
            self.put(ob, n, v)
        bpy.context.scene.world = self.world or bpy.context.scene.world
        if not hasattr(bpy.context.scene.eevee, 'use_bloom'):
            glow_nodes(bpy.context.scene, False)


def glow_nodes(sc, on):
    """A bloom pass in our own compositor tree; the user's tree is put back afterwards."""
    try:
        if hasattr(sc, 'compositing_node_group'):           # Blender 5
            old = sc.get('_sb_comp', None)
            cur = sc.compositing_node_group
            if not on:
                if cur and cur.name == 'SKYBREAK_Glow':
                    sc.compositing_node_group = bpy.data.node_groups.get(old) if old else None
                return
            t = bpy.data.node_groups.get('SKYBREAK_Glow')
            if not t:
                t = bpy.data.node_groups.new('SKYBREAK_Glow', 'CompositorNodeTree')
                t.interface.new_socket('Image', in_out='OUTPUT', socket_type='NodeSocketColor')
                a, g, o = t.nodes.new('CompositorNodeRLayers'), t.nodes.new('CompositorNodeGlare'), t.nodes.new('NodeGroupOutput')
                g.inputs['Type'].default_value = 'Bloom'
                for k, v in (('Threshold', 1.0), ('Strength', .35), ('Size', .45)):
                    if k in g.inputs:
                        g.inputs[k].default_value = v
                t.links.new(a.outputs[0], g.inputs[0])
                t.links.new(g.outputs[0], o.inputs[0])
            if cur and cur.name != t.name:
                sc['_sb_comp'] = cur.name
            sc.compositing_node_group = t
        elif on and not (sc.use_nodes and sc.node_tree and sc.node_tree.nodes.get('SB_glare') is None and len(sc.node_tree.nodes) > 2):
            sc.use_nodes = True
            t = sc.node_tree
            if not t.nodes.get('SB_glare'):
                t.nodes.clear()
                a, g, o = t.nodes.new('CompositorNodeRLayers'), t.nodes.new('CompositorNodeGlare'), t.nodes.new('CompositorNodeComposite')
                g.name = 'SB_glare'
                g.glare_type = 'BLOOM'
                for k, v in (('threshold', 1.0), ('size', 7), ('mix', -.4)):
                    if hasattr(g, k):
                        setattr(g, k, v)
                t.links.new(a.outputs[0], g.inputs[0])
                t.links.new(g.outputs[0], o.inputs[0])
    except Exception as e:
        print('SKYBREAK: glow unavailable (%s)' % e)


class Game:
    handles = ()

    def __init__(self, context, area):
        self.window = context.window
        self.area = area
        self.ptr = area.as_pointer()
        self.save = save.load()
        s = self.save['settings']
        self.vp = Viewport(area)
        self.vp.prepare(s['quality'])
        self.audio = audio.Audio(s['sfx'], s['music'])
        self.ui, self.fx = hud.UI(), fx.Effects()
        self.inp = P.Inp()
        self.keys = set()
        self.edge = set()
        self.screen, self.back = 'menu', 'menu'
        self.page = (min(100, self.save['last']) - 1) // 10
        self.running = False
        self.demo = None
        self.lv = self.view = self.pl = self.world = None
        self.yaw = self.pitch = 0.0
        self.roll = self.tilt = 0.0
        self.dist, self.fov, self.lift = 6.0, 88.0, .6
        self.eye = Vector((0, 0, 5))
        self.right, self.up = Vector((1, 0, 0)), Vector((0, 0, 1))
        self.shake = 0.0
        self.acc = 0.0
        self.t = 0.0
        self.last = time.perf_counter()
        self.flash, self.flash_col = 0.0, (1, 1, 1)
        self.toast, self.toast_t, self.toast_col = '', 0.0, (1, 1, 1)
        self.popups = []
        self.target = None
        self.chase_gap = 99.0
        self.phase = 0.0
        self.face = 0.0
        self.squash, self.squash_v = 1.0, 0.0
        self.land_t = 0.0
        self.step_side = 0
        self.low = 0.0              # camera dips under monkey bars
        self.style, self.style_n, self.hang_t = None, 0, 9.0
        self.result = None
        self.ghost_data, self.ghost_rec = None, []
        self.warp = False
        self.mx = self.my = None
        self.captured = False
        self.error = None
        self.frames, self.fps = 0, 60.0
        rig = bpy.data.objects.get('SB_Runner')
        if not rig or not any(c.type == 'MESH' for c in rig.children):
            rig = C.build(self.save['jacket'], self.save['trail'])
        C.recolor(self.save['jacket'], self.save['trail'])
        rig.rotation_mode = 'QUATERNION'
        self.rig_ob = rig
        self.rig = C.Rig(rig)
        self.ghosts = [bpy.data.meshes.get('SB_ghost%d' % k) for k in range(6)]
        if not all(self.ghosts):
            self.ghosts = C.ghost_meshes(rig)
        self.handles = []
        self.load(min(100, self.save['last']), demo=True)

    # -------------------------------------------------------------------- setup --
    def region(self):
        for r in self.area.regions:
            if r.type == 'WINDOW':
                return r
        return None

    def times(self, n):
        from .baked import BAKED
        return BAKED[n]['times']

    def unlocked(self, n):
        return self.save['settings']['all'] or n <= self.save['unlocked']

    def need(self, key, i):
        return (JACKET_NEED if key == 'jacket' else TRAIL_NEED)[i]

    def load(self, n, demo=False):
        """Build one level. The previous one is removed first, so only one is ever in memory."""
        self.lv = LV.make(n)
        style = LV.WORLDS[self.lv.world][2]
        self.view = art.LevelView(self.lv, style, low=self.save['settings']['quality'] == 0)
        ob = bpy.data.objects.new('SB_ghost', self.ghosts[0])
        self.view.col.objects.link(ob)
        ob.hide_viewport = False
        ob.location = (0, 0, -900)
        self.ghost_ob = ob
        self.demo = None
        if demo:                         # behind the menu the test bot shows off the level
            rec = []
            r = bot.solve(self.lv, bot.route(self.lv, 'all'), rec=rec)
            self.demo = [tuple(getattr(P.Inp(), k) for k in P.Inp.__slots__)] * 12 + rec if r['ok'] else None
        self.begin()
        self.audio.play_music(self.lv.world)

    def begin(self):
        """Start the loaded level from the top."""
        self.world = P.World(self.lv)
        self.pl = P.Player(self.world)
        self.prev = (self.pl.x, self.pl.y, self.pl.z)
        self.demo_i = 0
        self.fx.clear()
        self.popups = []
        self.ghost_rec = []
        self.view.gem_on = True
        self.ghost_data = self._ghost_load(self.lv.n) if self.save['settings']['ghost'] else None
        self.result = None
        self.toast_t = 0
        self.acc = 0.0
        self.running = True
        self.last = time.perf_counter()
        self.reset_view()

    def reset_view(self):
        self.yaw, self.pitch = self.pl.yaw, -.20
        self.face = self.pl.yaw
        self.roll = 0.0
        self.dist = 5.6
        self.prev = (self.pl.x, self.pl.y, self.pl.z)
        self.fx.trail.clear()

    def play(self, n):
        if self.lv.n != n:
            self.load(n)
        else:
            self.demo = None
            self.begin()
        self.save['last'] = n
        self.go('play')

    def go(self, screen):
        self.screen = screen
        self.ui.focus = 0
        self.keys.clear()
        self.edge.clear()
        self.capture(screen == 'play')
        self.audio.tune(1.0, 1.0 if screen in ('play', 'results', 'menu') else .55)
        if screen != 'play':
            self.audio.grind(False)

    def capture(self, on):
        """Hide and hold the mouse while playing, give it back in menus."""
        if on and not self.captured:
            self.window.cursor_modal_set('NONE')
            r = self.region()
            if r:
                self.window.cursor_warp(r.x + r.width // 2, r.y + r.height // 2)
            self.mx = None
        elif not on and self.captured:
            self.window.cursor_modal_restore()
        self.captured = on

    # -------------------------------------------------------------------- input --
    def mouse_move(self, ev):
        r = self.region()
        self.ui.mouse = (ev.mouse_x - r.x, ev.mouse_y - r.y)
        if self.screen != 'play':
            if self.mx is None or abs(ev.mouse_x - self.mx) + abs(ev.mouse_y - self.my) > 2:
                self.ui.keys = False
            self.mx, self.my = ev.mouse_x, ev.mouse_y
            return
        cx, cy = r.x + r.width // 2, r.y + r.height // 2
        x, y = ev.mouse_x, ev.mouse_y
        if self.mx is None:
            self.mx, self.my = x, y
            return
        dx, dy = x - self.mx, y - self.my
        if self.warp and abs(x - cx) + abs(y - cy) < abs(dx) + abs(dy):
            dx, dy = x - cx, y - cy              # first event after the pointer was re-centred
            self.warp = False
        self.mx, self.my = x, y
        s = self.save['settings']
        k = .0024 * s['mouse']
        self.yaw -= dx * k * self.pl.g
        self.pitch = P.clamp(self.pitch + dy * k * (-1 if s['invert'] else 1), -1.35, 1.15)
        if abs(x - cx) > r.width * .22 or abs(y - cy) > r.height * .22:
            self.window.cursor_warp(cx, cy)
            self.warp = True

    def key(self, ev):
        """Returns True when the game should close."""
        t, down = ev.type, ev.value == 'PRESS'
        if t in ('LEFT_SHIFT', 'RIGHT_SHIFT'):
            t = 'SHIFT'
        if t in ('LEFT_CTRL', 'RIGHT_CTRL'):
            t = 'CTRL'
        if t == 'ESC' and down:
            return True
        if not down:
            if ev.value == 'RELEASE':
                self.keys.discard(t)
            return False
        if getattr(ev, 'is_repeat', False):
            return False
        if self.screen == 'play':
            if t in ('P', 'TAB'):
                self.go('pause')
                self.audio.play('ui')
                return False
            if t == 'R':
                self.restart()
                return False
            if t not in self.keys:
                self.edge.add(t)
            self.keys.add(t)
            return False
        if t in ('P', 'TAB') and self.screen == 'pause':
            self.go('play')
        elif t in ('UP_ARROW', 'W'):
            self.ui.move_focus(0, 1)
        elif t in ('DOWN_ARROW', 'S'):
            self.ui.move_focus(0, -1)
        elif t in ('LEFT_ARROW', 'A'):
            self.ui.move_focus(-1, 0)
        elif t in ('RIGHT_ARROW', 'D'):
            self.ui.move_focus(1, 0)
        elif t in ('RET', 'NUMPAD_ENTER', 'SPACE') and self.ui.old_buttons:
            b = self.ui.old_buttons[min(self.ui.focus, len(self.ui.old_buttons) - 1)]
            if b[5]:
                return self.press(b[0])
        elif t == 'BACK_SPACE' and self.screen not in ('menu', 'results', 'pause'):
            return self.press('back')
        elif t == 'LEFTMOUSE':
            self.ui.keys = False
            hit = self.ui.hit(*self.ui.mouse)
            if hit is not None:
                return self.press(hit)
        return False

    def restart(self):
        p = self.pl
        if p.finished:
            return
        p.spawn()
        p.ev('respawn')
        self.reset_view()

    def press(self, b):
        """A menu button was chosen. Returns True to quit."""
        self.audio.play('ok')
        S = self.save['settings']
        if b == 'quit':
            return True
        if b == 'continue':
            self.play(min(100, self.save['last']))
        elif b in ('levels', 'settings', 'custom', 'controls'):
            if self.screen in ('menu', 'pause', 'results'):
                self.back = self.screen
            self.page = self.lv.world if b == 'levels' else self.page
            self.go(b)
        elif b == 'back':
            save.store(self.save)
            self.go(self.back)
        elif b == 'resume':
            self.go('play')
        elif b == 'checkpoint':
            self.go('play')
            self.restart()
        elif b == 'retry':
            self.play(self.lv.n)
        elif b == 'next':
            self.play(self.lv.n + 1)
        elif b == 'menu':
            save.store(self.save)
            self.load(self.lv.n, demo=True)
            self.go('menu')
        elif isinstance(b, tuple):
            k, v = b
            if k == 'world':
                self.page = v
            elif k == 'level':
                self.play(v)
            elif k in ('jacket', 'trail'):
                self.save[k] = v
                C.recolor(self.save['jacket'], self.save['trail'])
            elif k in ('invert', 'ghost', 'all'):
                S[k] = not S[k]
            elif k == 'quality':
                S[k] = (S[k] + 1) % 3
                self.vp.quality(S[k])
            else:
                lo, hi, st = {'mouse': (.2, 3, .1), 'shake': (0, 1.5, .25), 'tilt': (0, 1.5, .25), 'fov': (.8, 1.25, .05),
                              'sfx': (0, 1, .1), 'music': (0, 1, .1)}[k]
                S[k] = round(P.clamp(S[k] + v * st, lo, hi), 2)
                self.audio.sfx, self.audio.mus = S['sfx'], S['music']
                self.audio.tune(1.0, .55)
        return False

    def read_input(self):
        """Keys plus camera direction -> one physics input."""
        i, k, e = self.inp, self.keys, self.edge
        f = ('W' in k) - ('S' in k)
        r = (('D' in k) - ('A' in k)) * self.pl.g
        c, s = math.cos(self.yaw), math.sin(self.yaw)
        x, y = c * f + s * r, s * f - c * r
        n = math.hypot(x, y)
        i.wx, i.wy = (x / n, y / n) if n else (0.0, 0.0)
        i.sprint = 'SHIFT' in k
        i.jump, i.held = 'SPACE' in e, 'SPACE' in k
        i.slide, i.slide_held = 'CTRL' in e, 'CTRL' in k
        i.dash, i.grap, i.slow = 'Q' in e, 'E' in k, 'F' in e
        i.trick = next((n for n, t in ((1, 'ONE'), (2, 'TWO'), (3, 'THREE'), (4, 'FOUR')) if t in e), 0)
        i.ax, i.ay = c, s
        if not n and i.dash:
            i.wx, i.wy = c, s
        e.clear()

    # --------------------------------------------------------------------- loop --
    def tick(self):
        now = time.perf_counter()
        dt = min(.1, now - self.last)
        self.last = now
        self.t += dt
        self.fps += (1 / max(dt, 1e-3) - self.fps) * .05
        self.ui.t = self.t
        live = self.screen == 'play' or self.demo and self.screen in ('menu', 'custom') or self.screen == 'results'
        if live:
            self.acc += dt
            n = 0
            while self.acc >= P.DT and n < 6:
                self.acc -= P.DT
                n += 1
                self.fixed_step()
            if n == 6:
                self.acc = 0.0
            self.present(dt, min(1.0, self.acc / P.DT))
        if self.result:
            self.result['age'] += dt
        self.toast_t -= dt
        self.flash = max(0, self.flash - dt * 3)
        self.popups = [(a, b, c + dt) for a, b, c in self.popups if c < 1.6]

    def fixed_step(self):
        p = self.pl
        self.prev = (p.x, p.y, p.z)
        if self.demo:
            if self.demo_i >= len(self.demo) or p.finished:
                self.begin()
                p = self.pl
            for k, v in zip(P.Inp.__slots__, self.demo[self.demo_i]):
                setattr(self.inp, k, v)
            self.demo_i += 1
        elif self.screen == 'results':
            self.inp.clear()
        else:
            self.read_input()
        slow = p.slow_t > 0
        p.step(self.inp)
        if self.screen == 'play' and not self.demo and p.tick % 4 == 0 and not p.finished:
            self.ghost_rec.append((p.x, p.y, p.z - p.g * p.H, self.face, p.g * (2 if p.state in ('air', 'swing', 'dash') else 1)))
        if slow and p.slow_t <= 0:
            self.sound('slowend')
        evs, p.events = p.events, []
        for e in evs:
            self.on_event(*e)

    def sound(self, name, vol=1.0, pitch=1.0):
        if self.demo:
            vol *= .25
        self.audio.play(name, vol, pitch)

    def say(self, text, col=(1, 1, 1), secs=1.6):
        self.toast, self.toast_col, self.toast_t = text, col, secs

    def on_event(self, name, val, x, y, z):
        p, fxs, pal = self.pl, self.fx, self.view.pal
        q = (x, y, z)
        S = self.save['settings']
        self.restyle(name, val)
        if name in ('jump', 'djump', 'dash', 'slide', 'vault', 'wallrun', 'walljump', 'grapple', 'release', 'rail', 'slam',
                    'slamhit', 'bounce', 'flip', 'slow', 'checkpoint', 'gem', 'clean', 'flow', 'die', 'respawn', 'bonk',
                    'badland', 'crack', 'nograpple', 'finish'):
            self.sound(name, 1.0, random.uniform(.96, 1.05) if name not in ('checkpoint', 'gem', 'flow', 'finish') else 1.0)
        elif name == 'slidejump':
            self.sound('jump', 1.0, .85)
        elif name == 'mantle':
            self.sound('vault', .8, 1.1)
        elif name in ('railoff', 'fling', 'barsdrop'):
            self.sound('release', .6, 1.0 if name == 'railoff' else 1.2)
        elif name == 'bars':
            self.sound('vault', .9, 1.35)
        elif name in ('scale', 'leap'):
            self.sound('wallrun', .8, 1.2 if name == 'scale' else 1.4)
        elif name == 'trickstart':
            self.sound('trick')
        if name == 'jump' or name == 'slidejump':
            self.squash_v += 3.2
            fxs.burst(q, 6, (.5, .5, .55), 2.0, .8, .10, .35, 2)
        elif name == 'djump':
            self.squash_v += 2.5
            fxs.burst(q, 14, pal['trim'], 3.4, .4, .08, .4, 2)
        elif name == 'land':
            f = min(1.0, val / 9)
            self.squash_v -= 2.0 + 5 * f
            self.land_t = .10 + .16 * f if val > 2.2 else 0
            self.shake = max(self.shake, .10 * f if val > 3 else 0)
            fxs.burst(q, int(5 + 12 * f), (.55, .55, .6), 2.2 + 3 * f, .8, .12, .45, 2)
            self.sound('land', .35 + .65 * f, random.uniform(.9, 1.1))
        elif name in ('slamhit', 'bounce'):
            self.squash_v += 5
            self.shake = max(self.shake, .30 if name == 'slamhit' or val > 7 else .08)
            fxs.burst(q, 34, pal['accent'], 8.0, 3.5, .12, .6, 10)
        elif name == 'rail':
            fxs.burst(q, 12, (1, .8, .3), 4, 3, .05, .4)
        elif name == 'dash':
            self.shake = max(self.shake, .06)
            fxs.burst((x, y, z + 1), 18, pal['trim'], 2.5, 1.5, .09, .4, 0, (-p.ddx * 7, -p.ddy * 7, 0))
        elif name in ('bars', 'fling'):
            self.squash_v += 2.0
            self.hang_t = 0.0
            fxs.burst((x, y, z + 2.1), 12, pal['accent'], 2.6, 1.5, .06, .4)
        elif name in ('scale', 'leap'):
            fxs.burst((x, y, z + .4), 10, (.6, .6, .65), 1.6, 2.2, .08, .4, 4)
        elif name in ('wallrun', 'walljump'):
            fxs.burst((x, y, z + .3), 10, pal['trim'], 2.5, 2, .07, .4)
        elif name == 'flip':
            self.flash, self.flash_col = .35, (.7, .3, 1)
        elif name == 'slow':
            self.flash, self.flash_col = .3, (.2, .5, 1)
        elif name == 'crack':
            fxs.burst(q, 10, (.6, .45, .3), 2, 1, .10, .5)
        elif name == 'trick':
            pass
        elif name == 'clean':
            nm = P.TRICKS[p.hist[-1]][0]
            rep = p.hist[-6:-1].count(p.hist[-1])
            self.popups.append(('%s%s' % (nm, '  repeat' if rep else ''), (1, .85, .2) if not rep else (.6, .6, .65), 0))
            fxs.burst(q, 16, (1, .85, .25), 4, 2.5, .07, .5)
        elif name == 'badland':
            self.shake = max(self.shake, .22)
            self.popups.append(('BAD LANDING', (1, .25, .2), 0))
        elif name == 'combo_lost' and val > 1:
            self.popups.append(('COMBO LOST', (1, .3, .25), 0))
        elif name == 'flow':
            self.say('FLOW STATE', (1, .4, .9), 1.2)
            self.flash, self.flash_col = .35, (.4, 1, 1)
        elif name == 'checkpoint':
            self.say('CHECKPOINT', (.2, 1, .5))
            fxs.burst((x, y, z + 1), 40, (.2, 1, .5), 6, 5, .08, .8)
        elif name == 'gem':
            self.say('HIDDEN SHARD', (1, .85, .25), 2.2)
            fxs.burst((x, y, z + 1), 50, (1, .85, .25), 7, 6, .08, 1.0)
            self.view.gem_on = False
        elif name == 'die':
            self.flash, self.flash_col = .8, (1, .1, .1) if p.why != 'fall' else (.0, .0, .0)
            self.shake = max(self.shake, .35 if p.why != 'fall' else 0)
            fxs.burst((x, y, z + 1), 40, C.JACKETS[self.save['jacket']][1], 8, 6, .09, .8)
        elif name == 'respawn':
            self.reset_view()
            self.dist = 3.5
            fxs.burst(q, 24, pal['trim'], 3, 6, .07, .6, 4)
        elif name == 'finish' and self.screen == 'play' and not self.demo:
            self.finish()
        self.shake = min(self.shake, .5) * (1 if S['shake'] else 0)

    def restyle(self, name, val):
        """Free style: dress an ordinary move up with the next vault, twist, flip or roll."""
        if name == 'land' and val > 3.2 and self.pl.speed > 7:
            name = 'roll'
        if name in C.STYLE:
            k = self.style_n = self.style_n + 1
            turn, secs, pose = C.STYLE[name][k % len(C.STYLE[name])]
            self.style = [turn, secs, pose, 0.0, name]

    def finish(self):
        p, n, sv = self.pl, self.lv.n, self.save
        t = round(p.time, 2)
        old = sv['best'].get(str(n))
        new = old is None or t < old
        first = old is None
        msg = ''
        if new:
            sv['best'][str(n)] = t
            sv['ghosts'][str(n)] = self._ghost_pack()
        before = len(sv['gems'])
        if p.gem and n not in sv['gems']:
            sv['gems'].append(n)
        for tab, need, kind in ((C.JACKETS, JACKET_NEED, 'jacket'), (C.TRAILS, TRAIL_NEED, 'trail')):
            for (nm, _), k in zip(tab, need):
                if before < k <= len(sv['gems']):
                    msg = 'New %s unlocked: %s' % (kind, nm)
        if n == sv['unlocked'] and n < 100:
            sv['unlocked'] = n + 1
            if n % 10 == 0:
                msg = 'WORLD %d UNLOCKED: %s' % (n // 10 + 1, LV.WORLDS[n // 10][0].upper())
        sv['last'] = min(100, max(sv['last'], n + 1)) if n == sv['last'] and first else sv['last']
        sv['score'][str(n)] = max(p.score, sv['score'].get(str(n), 0))
        m = hud.medal(self.lv.times, t)
        self.result = dict(time=t, old=old, new=new, medal=m, deaths=p.deaths, combo=p.best_combo, score=p.score,
                           gem=n in sv['gems'], unlock=msg, age=0.0)
        save.store(sv)
        if m < 4:
            self.audio.play('medal', .8)
        self.go('results')

    # -------------------------------------------------------------------- ghost --
    def _ghost_pack(self):
        q = lambda v: int(P.clamp(v * 20, -32000, 32000))       # noqa: E731
        raw = b''.join(struct.pack('<4hb', q(x), q(y), q(z), int(((a + math.pi) % P.TAU - math.pi) * 1000), g)
                       for x, y, z, a, g in self.ghost_rec[:9000])
        return base64.b85encode(zlib.compress(raw, 9)).decode()

    def _ghost_load(self, n):
        s = self.save['ghosts'].get(str(n))
        try:
            raw = zlib.decompress(base64.b85decode(s)) if s else b''
            return [(a / 20, b / 20, c / 20, d / 1000, g) for a, b, c, d, g in struct.iter_unpack('<4hb', raw)]
        except Exception:
            return None

    def _ghost_show(self):
        d, o = self.ghost_data, self.ghost_ob
        i = self.pl.time * 15
        if not d or self.demo or int(i) + 1 >= len(d):
            if o.location.z > -800:
                o.location = (0, 0, -900)
            return
        a, b, u = d[int(i)], d[int(i) + 1], i % 1
        o.location = [a[k] + (b[k] - a[k]) * u for k in range(3)] if math.dist(a[:3], b[:3]) < 6 else a[:3]
        g = 1 if a[4] > 0 else -1
        near = math.dist(o.location, (self.pl.x, self.pl.y, self.pl.z)) < 2.2
        o.rotation_mode = 'QUATERNION'
        o.rotation_quaternion = Quaternion((0, 0, 1), a[3] - math.pi / 2) @ Quaternion((0, 1, 0), 0 if g > 0 else math.pi)
        me = self.ghosts[4 if abs(a[4]) == 2 else int(self.t * 11) % 4]
        if o.data != me:
            o.data = me
        o.scale = (.01,) * 3 if near else (1, 1, 1)

    # ------------------------------------------------------------- presentation --
    def present(self, dt, a):
        p, w = self.pl, self.world
        x, y, z = (self.prev[k] + ((p.x, p.y, p.z)[k] - self.prev[k]) * a for k in range(3))
        if math.dist(self.prev, (p.x, p.y, p.z)) > 4:
            x, y, z = p.x, p.y, p.z
        S = self.save['settings']
        # gravity roll and wall tilt
        want = 0.0 if p.g > 0 else math.pi
        self.roll += (want - self.roll) * (1 - math.exp(-9 * dt))
        lean = 0.0
        if p.state == 'wall' and p.wn:
            side = p.wn[0] * math.sin(self.yaw) - p.wn[1] * math.cos(self.yaw)      # wall normal along camera right
            lean = .22 * P.clamp(side, -1, 1) * p.g
        elif p.state == 'rail':
            lean = .05 * math.sin(self.t * 2.5)
        self.tilt += (lean * S['tilt'] - self.tilt) * (1 - math.exp(-8 * dt))
        if self.demo:                    # menu camera orbits the bot
            v = math.atan2(p.vy, p.vx) if p.speed > 3 else self.face
            aim = v + .55 * math.sin(self.t * .25)
            self.yaw += ((aim - self.yaw + math.pi) % P.TAU - math.pi) * (1 - math.exp(-1.8 * dt))
            self.pitch += (-.24 - self.pitch) * dt
        self._runner(dt, x, y, z)
        self._camera(dt, x, y, z)
        self._trails(dt, x, y, z)
        self.fx.update(dt)
        self.view.update(w, self.t, (x, y, z), p.cp, self.eye)
        self._ghost_show()
        self.audio.grind(p.state == 'rail' and self.screen == 'play', p.rail_v)
        self.audio.tune(.72 if p.slow_t > 0 else 1.0, 1.0 if self.screen == 'play' else .7)
        self.target = p.best_anchor(math.cos(self.yaw), math.sin(self.yaw)) if p.can['grapple'] and self.lv.anchors else None
        if self.lv.chase:
            if self.lv.chase['kind'] == 'lava':
                self.chase_gap = (p.feet - w.lava_z()) * 3 if w.chase_t >= 0 else 99
            else:
                self.chase_gap = p.prog_s - w.chase_s() if w.chase_t >= 0 else 99
            if self.chase_gap < 12 and not self.demo:
                self.shake = max(self.shake, .05 * (1 - self.chase_gap / 12))

    def _runner(self, dt, x, y, z):
        """Choose a pose from the physics state and blend to it."""
        p = self.pl
        sp = p.speed
        if p.state == 'rail':
            h = math.atan2(p.vy, p.vx)
        elif self.screen == 'results':
            h = self.face
        elif p.state == 'scale':
            h = math.atan2(-p.wn[1], -p.wn[0])
        else:
            h = math.atan2(p.vy, p.vx) if sp > .8 else self.face
        d = (h - self.face + math.pi) % P.TAU - math.pi
        self.face += d * (1 - math.exp(-15 * dt))
        flip, rate = None, 16.0
        st = p.state
        cyc = self.phase
        if p.trick and st == 'air':
            u = p.trick_t / P.TRICKS[p.trick][2]
            flip, nm = C.trick_quat(p.trick, min(1, u))
            pose = C.POSES[nm] if u < .82 else C.POSES['fall']
            rate = 20
        elif self.screen == 'results':
            pose = C.POSES['cheer']
        elif st == 'ground':
            if p.sliding:
                pose = C.POSES['slide']
                rate = 22
                if sp > 5 and random.random() < .7:
                    self.fx.burst((x, y, z - p.g * p.H), 1, (1, .75, .3), 1.5, 2 * p.g, .05, .35, 6, (-p.vx * .2, -p.vy * .2, 0))
            elif p.stumble > 0:
                pose = C.POSES['stumble']
            elif sp < .9:
                pose = C.idle_pose(self.t)
                rate = 10
            else:
                self.phase += sp * dt / (2.3 + sp * .13)
                pose = C.run_pose(self.phase, min(1.35, sp / 11))
                rate = 30
                if self.land_t > 0:
                    pose = C.POSES['land']
        elif st == 'wall':
            self.phase += sp * dt / 3.7
            side = p.wn[0] * math.sin(self.face) - p.wn[1] * math.cos(self.face)
            pose = C.wallrun_pose(self.phase, (-1 if side > 0 else 1) * p.g)
            rate = 30
            if random.random() < .4:
                self.fx.burst((x - p.wn[0] * .35, y - p.wn[1] * .35, z - p.g * .8), 1, self.view.pal['trim'], 1, 1.5, .05, .4, 5)
        elif st == 'rail':
            pose = C.POSES['grind']
            self.fx.burst((x, y, z - p.g * p.H), 2, (1, .8, .35), 2.5, 2.5, .045, .4, 12, (-p.vx * .25, -p.vy * .25, 1))
        elif st == 'bars':
            self.phase += abs(p.rail_v) * dt / 3.2
            self.hang_t += dt
            pose = C.bars_pose(self.phase, abs(p.rail_v) / 7)
            rate = 26
        elif st == 'scale':
            self.phase += (abs(p.vu) + sp) * dt / 2.6
            pose = C.scale_pose(self.phase, (abs(p.vu) + sp) / 4)
            rate = 26
        else:
            pose = C.POSES[{'swing': 'grapple', 'dash': 'dash', 'slam': 'slam', 'climb': 'vault'}.get(st) or
                           ('jump' if p.vu > -1.5 else 'fall')]
            rate = 24 if st in ('dash', 'climb', 'slam') else 11
        if self.style:
            # keep a started turn going to its end, faster once the next move has begun
            o = self.style
            free = st in (('ground', 'climb') if o[4] in ('vault', 'roll') else ('air',)) and not p.sliding
            o[3] += dt / o[1] * (1 if free else 3)
            if o[3] >= 1 or p.trick or p.dead > 0 or not free and not o[0]:
                self.style = None
            else:
                if o[0]:
                    flip = C.trick_quat(o[0], o[3])[0]
                if free and o[3] < .8:
                    pose, rate = C.POSES[o[2]], 24
        self.land_t -= dt
        if int(self.phase * 2) != int(cyc * 2):
            self.step_side ^= 1
            self.sound('step%d' % self.step_side, 1.0, random.uniform(.85, 1.15) * (1.7 if st == 'bars' else 1))
            if sp > 9 and st != 'bars':
                self.fx.burst((x, y, z - p.g * p.H), 2, (.4, .4, .45), 1, .6, .08, .3, 1)
        drag = min(1.0, math.sqrt(sp ** 2 + p.vu ** 2 * .5 + .01) / 11) if st != 'ground' or sp > 1 else .08
        pose = dict(pose, **C.scarf_pose(self.t, drag, P.clamp(-p.vu / 14, -1, 1) if st != 'ground' else 0, P.clamp(d * 3, -1, 1)))
        self.rig.apply(pose, dt, rate, flip)
        # squash and stretch spring
        self.squash_v += (1 - self.squash) * 260 * dt
        self.squash_v *= math.exp(-15 * dt)
        self.squash = P.clamp(self.squash + self.squash_v * dt, .72, 1.25)
        o = self.rig_ob
        fwd = Vector((math.cos(self.face), math.sin(self.face), 0))
        roll = Quaternion(fwd, self.roll)
        extra = Quaternion()
        if st == 'swing' and p.anchor is not None:
            v = Vector(self.lv.anchors[p.anchor]) - Vector((x, y, z))
            extra = (roll @ Vector((0, 0, 1))).rotation_difference(v.normalized())
            extra = Quaternion().slerp(extra, .75)
        elif st == 'wall' and p.wn:
            extra = Quaternion(fwd, .16 * (1 if side > 0 else -1))
        elif st == 'bars':              # swing from the hands: a big swing on the catch, a small one per grab
            a = 1.0 * math.exp(-2.6 * self.hang_t) * math.sin(6.5 * self.hang_t + .5) + \
                .26 * math.sin(self.phase * 2 * P.TAU) * min(1, abs(p.rail_v) / 6)
            extra = Quaternion((math.sin(self.face), -math.cos(self.face), 0), a)
        q = extra @ roll @ Quaternion((0, 0, 1), self.face - math.pi / 2)
        upv = q @ Vector((0, 0, 1))
        o.rotation_quaternion = q
        o.location = Vector((x, y, z)) - upv * p.H
        if st == 'bars':
            o.location = Vector((x, y, z + P.HANG)) - upv * (P.HANG + p.H)
        w = 1 / math.sqrt(self.squash)
        o.scale = (w, w, self.squash) if p.dead <= 0 else (.001,) * 3
        # grapple rope from the raised hand
        self.fx.rope = None
        if st == 'swing' and p.anchor is not None:
            hand = o.matrix_basis @ self.rig.pb['hand.R'].tail
            self.fx.rope = (tuple(hand), self.lv.anchors[p.anchor], self.view.pal['accent'])
        # blob shadow straight below, the best depth cue for judging landings
        self.fx.shadow = None
        if p.dead <= 0:
            ray = self.world.raycast((x, y, z), (0, 0, -float(p.g)), 26.0, 0.0)
            if ray < 26:
                k = max(0, ray - p.H) / 26
                self.fx.shadow = (x, y, z - p.g * (ray - .035), .42 + .5 * k, .75 - .45 * k)

    def _trails(self, dt, x, y, z):
        p = self.pl
        col = C.TRAILS[self.save['trail']][1] or hud._hue(self.t)
        flow = p.flow_t > 0
        k = max(0, min(1, (p.speed - 10) / 8))
        wd = (.34 if flow else .15) * (1 if flow else k)
        if flow:
            col = tuple(min(1, c + .25) for c in col)
        self.fx.trail.append(((x, y, z + .25 * p.g), col, wd))
        if flow and random.random() < .6:
            self.fx.burst((x, y, z), 1, col, 1.2, 1, .06, .5, -1)

    def _camera(self, dt, x, y, z):
        p, S = self.pl, self.save['settings']
        c, s = math.cos(self.yaw), math.sin(self.yaw)
        f = Vector((c, s, 0))
        r0, u0 = Vector((s, -c, 0)), Vector((0, 0, 1))
        cr, sr = math.cos(self.roll), math.sin(self.roll)
        right, up = r0 * cr + u0 * sr, u0 * cr - r0 * sr
        look = f * math.cos(self.pitch) + up * math.sin(self.pitch)
        cup = up * math.cos(self.pitch) - f * math.sin(self.pitch)
        # look over the head, but duck with the runner when something low is above
        over = max(0.0, self.world.raycast((x, y, z), tuple(up), .62, .30) - .02)
        self.lift = min(over, self.lift + 2.5 * dt)
        head = Vector((x, y, z)) + up * self.lift
        want = 5.4 + min(1.6, max(0, p.speed - 9) * .12) + (1.0 if p.state in ('swing', 'rail', 'bars') else 0)
        self.low += ((p.state == 'bars') - self.low) * (1 - math.exp(-(6 if p.state == 'bars' else 1.8) * dt))
        back = -look * want + up * (.55 - 1.9 * self.low) + right * .25
        L = back.length
        d = back / L
        # the camera is a small sphere: it stops before touching anything solid
        hit = self.world.raycast(tuple(head), tuple(d), L, .28)
        hit = max(0.0, hit - .05)
        self.dist = hit if hit < self.dist else self.dist + (hit - self.dist) * (1 - math.exp(-6 * dt))
        eye = head + d * min(self.dist, hit)
        if self.shake > .001:
            k = self.shake * S['shake']
            eye += right * (math.sin(self.t * 71) * k * .35) + cup * (math.sin(self.t * 83 + 1) * k * .35)
            self.shake *= math.exp(-6.5 * dt)
        t = self.tilt
        right2 = right * math.cos(t) + cup * math.sin(t)
        up2 = cup * math.cos(t) - right * math.sin(t)
        self.eye, self.right, self.up, self.look = eye, right2, up2, look
        fov = 86 + min(16, max(0, p.speed - 9) * 1.5) + (7 if p.flow_t > 0 else 0) + (9 if p.state == 'dash' else 0) \
            - (6 if p.slow_t > 0 else 0)
        self.fov += (fov - self.fov) * (1 - math.exp(-7 * dt))
        m = Matrix((right2, up2, -look)).transposed()
        rv = self.vp.rv
        rv.view_rotation = m.to_quaternion()
        rv.view_distance = 4.0
        rv.view_location = eye + look * 4.0
        a = math.radians(min(130, self.fov * S['fov']))
        self.vp.space.lens = P.clamp(36.0 / math.tan(a / 2), 8, 120)

    def project(self, q):
        r = self.region()
        v = self.vp.rv.perspective_matrix @ Vector((*q, 1))
        if v.w <= .1:
            return None
        return ((v.x / v.w + 1) * r.width / 2, (v.y / v.w + 1) * r.height / 2)

    # ------------------------------------------------------------------ drawing --
    def draw3d(self):
        if self.error or bpy.context.area is None or bpy.context.area.as_pointer() != self.ptr:
            return
        try:
            self.fx.draw(tuple(self.right), tuple(self.up), tuple(self.eye))
        except Exception:
            self.error = traceback.format_exc()

    def draw2d(self):
        if self.error or bpy.context.area is None or bpy.context.area.as_pointer() != self.ptr:
            return
        try:
            r = bpy.context.region
            u = self.ui
            u.begin(r.width, r.height, self.t)
            if self.screen == 'play':
                hud.draw_hud(u, self)
            else:
                hud.SCREENS[self.screen](u, self)
            u.end()
            self.frames += 1
        except Exception:
            self.error = traceback.format_exc()

    def close(self):
        """Undo everything. Each part is independent so one failure cannot skip the rest."""
        def attempt(fn):
            try:
                fn()
            except Exception:
                traceback.print_exc()
        attempt(lambda: self.window.cursor_modal_restore())
        for h in self.handles:
            attempt(lambda h=h: bpy.types.SpaceView3D.draw_handler_remove(h, 'WINDOW'))
        self.handles = []
        attempt(self.audio.close)
        attempt(lambda: save.store(self.save))
        attempt(self.vp.restore)
        attempt(lambda: diorama(self.rig_ob))
        attempt(self.area.tag_redraw)


def diorama(rig=None):
    """What the .blend shows when nobody is playing: level 1 with the runner on the start pad."""
    lv = LV.make(1)
    view = art.LevelView(lv, 'neon')
    rig = rig or bpy.data.objects.get('SB_Runner')
    if rig:
        rig.rotation_mode = 'QUATERNION'
        rig.location, rig.scale = lv.cps[0]['pos'], (1, 1, 1)
        rig.rotation_quaternion = Quaternion((0, 0, 1), -math.pi / 2)
        C.Rig(rig).apply(dict(C.idle_pose(0), **C.scarf_pose(0, .5)), 1, snap=True)
    return view


class SKYBREAK_OT_play(bpy.types.Operator):
    """Play SKYBREAK in this viewport. Esc quits"""
    bl_idname = 'skybreak.play'
    bl_label = 'Play SKYBREAK'
    bl_options = {'REGISTER'}

    @classmethod
    def poll(cls, context):
        return GAME is None

    def invoke(self, context, event):
        global GAME
        area = context.area if context.area and context.area.type == 'VIEW_3D' else \
            next((a for a in context.window.screen.areas if a.type == 'VIEW_3D'), None)
        if area is None:
            self.report({'ERROR'}, 'SKYBREAK needs a 3D viewport')
            return {'CANCELLED'}
        if context.mode != 'OBJECT':
            bpy.ops.object.mode_set(mode='OBJECT')
        self.timer = None
        try:
            GAME = object.__new__(Game)          # known before it starts, so a failed start is undone too
            GAME.__init__(context, area)
            add = bpy.types.SpaceView3D.draw_handler_add
            GAME.handles = [add(GAME.draw3d, (), 'WINDOW', 'POST_VIEW'), add(GAME.draw2d, (), 'WINDOW', 'POST_PIXEL')]
            self.timer = context.window_manager.event_timer_add(P.DT, window=context.window)
        except Exception:
            traceback.print_exc()
            self.report({'ERROR'}, 'SKYBREAK could not start, see the system console')
            self.stop(context)
            return {'CANCELLED'}
        context.window_manager.modal_handler_add(self)
        return {'RUNNING_MODAL'}

    def execute(self, context):
        return self.invoke(context, None)

    def modal(self, context, event):
        g = GAME
        if g is None:
            return {'CANCELLED'}
        try:
            if g.error:
                raise RuntimeError(g.error)
            if g.area.type != 'VIEW_3D' or g.region() is None:       # the viewport went away
                raise RuntimeError('the 3D viewport was closed')
            if event.type == 'TIMER':
                g.tick()
                g.area.tag_redraw()
            elif event.type == 'MOUSEMOVE':
                g.mouse_move(event)
            elif event.type == 'WINDOW_DEACTIVATE':
                g.keys.clear()
                if g.screen == 'play':
                    g.go('pause')
            elif event.value in ('PRESS', 'RELEASE'):
                if g.key(event):
                    self.stop(context)
                    return {'FINISHED'}
        except Exception:
            traceback.print_exc()
            self.report({'ERROR'}, 'SKYBREAK stopped after an error, see the system console')
            self.stop(context)
            return {'CANCELLED'}
        return {'RUNNING_MODAL'}

    def cancel(self, context):
        self.stop(context)

    def stop(self, context):
        global GAME
        g, GAME = GAME, None
        if self.timer:
            try:
                context.window_manager.event_timer_remove(self.timer)
            except Exception:
                pass
            self.timer = None
        if g:
            g.close()


class SKYBREAK_PT_panel(bpy.types.Panel):
    bl_label = 'SKYBREAK'
    bl_idname = 'SKYBREAK_PT_panel'
    bl_space_type = 'VIEW_3D'
    bl_region_type = 'UI'
    bl_category = 'SKYBREAK'

    def draw(self, context):
        col = self.layout.column()
        big = col.column()
        big.scale_y = 2.4
        big.operator('skybreak.play', icon='PLAY')
        col.separator()
        for k, v in hud.CONTROLS:
            row = col.split(factor=.34)
            row.label(text=k.title())
            row.label(text=v)


CLASSES = (SKYBREAK_OT_play, SKYBREAK_PT_panel)


def register():
    for c in CLASSES:
        bpy.utils.register_class(c)


def unregister():
    global GAME
    if GAME:
        GAME.close()
        GAME = None
    for c in reversed(CLASSES):
        bpy.utils.unregister_class(c)
