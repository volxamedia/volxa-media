"""Drive the real game in a real Blender window and take pictures.

    blender -y SKYBREAK.blend -P tools/test_gui.py -- OUTDIR level:seconds [level:seconds ...]

The bot's recorded inputs play each level through the live game loop. Also checks that
quitting puts every viewport setting back. Needs ImageMagick's `import` for screenshots.
"""
import os
import subprocess
import sys
import time
import traceback
import bpy

args = sys.argv[sys.argv.index('--') + 1:]
OUT, jobs = args[0], [a.split(':') for a in args[1:]]
bpy.context.preferences.view.show_splash = False
STATE = {'i': -1, 'n': 0, 'before': None, 'fps': []}


def look():
    a = next(a for a in bpy.context.window_manager.windows[0].screen.areas if a.type == 'VIEW_3D')
    sp, sc = a.spaces.active, bpy.context.scene
    return a, dict(shading=sp.shading.type, lens=round(sp.lens, 3), header=sp.show_region_header, ui=sp.show_region_ui,
                   overlays=sp.overlay.show_overlays, gizmo=sp.show_gizmo, clip=round(sp.clip_end, 1), engine=sc.render.engine,
                   persp=sp.region_3d.view_perspective, view=sc.view_settings.view_transform,
                   rot=tuple(round(v, 4) for v in sp.region_3d.view_rotation), objects=len(bpy.data.objects))


def fail():
    traceback.print_exc()
    print('GUI TEST FAILED')
    sys.stdout.flush()
    os._exit(1)


def step():
    try:
        from skybreak import game
        S = STATE
        win = bpy.context.window_manager.windows[0]
        if S['i'] < 0:
            a, S['before'] = look()
            r = next(r for r in a.regions if r.type == 'WINDOW')
            with bpy.context.temp_override(window=win, area=a, region=r):
                assert bpy.ops.skybreak.play('INVOKE_DEFAULT') == {'RUNNING_MODAL'}
            S['i'] = 0
            return .3
        g = game.GAME
        assert g is not None, 'the game stopped by itself'
        assert not g.error, g.error
        if S['n'] == 0:
            n, at = S['now'] = jobs[S['i']][0], float(jobs[S['i']][1])
            if n.isdigit():
                t = time.time()
                g.load(int(n), demo=True)
                S['load'] = time.time() - t
                assert g.demo, 'bot could not solve level ' + n
                g.screen = 'play'
                for _ in range(int(at * 60)):
                    g.fixed_step()
                    if _ % 3 == 0:
                        g.present(.05, 1)
                g.yaw = g.pl.yaw if g.pl.speed < 1 else __import__('math').atan2(g.pl.vy, g.pl.vx)
            else:
                g.back = 'menu'
                if n == 'results':
                    g.result = dict(time=31.27, old=33.9, new=True, medal=1, deaths=2, combo=7, score=2310, gem=True,
                                    unlock='WORLD 2 UNLOCKED: SUBWAY RUSH', age=1.5)
                g.screen = n
            S['f0'], S['t0'] = g.frames, time.time()
        S['n'] += 1
        busy = getattr(bpy.app, 'is_job_running', lambda k: False)('SHADER_COMPILATION')
        if S['n'] < 14 or busy and S['n'] < 80:      # let Blender finish compiling this world's shaders
            return .3
        n = S['now'][0]
        fps = (g.frames - S['f0']) / (time.time() - S['t0'])
        f = os.path.join(OUT, 'gui_%s.png' % n)
        subprocess.run(['import', '-window', 'root', f], check=True)
        print('%-8s ok  %4.1f fps (software renderer)  load %.2fs  state %s dead %d' % (n, fps, S.get('load', 0), g.pl.state, g.pl.deaths))
        S['n'] = 0
        S['i'] += 1
        if S['i'] < len(jobs):
            return .05
        subprocess.Popen(['xdotool', 'key', 'Escape'])          # quit like a person would
        bpy.app.timers.register(after, first_interval=2.0)
        return None
    except Exception:
        fail()


def after():
    try:
        from skybreak import game
        assert game.GAME is None, 'Esc did not close the game'
        a, now = look()
        diff = {k: (v, now[k]) for k, v in STATE['before'].items() if now[k] != v}
        assert not diff, 'not restored: %s' % diff
        print('Esc closed the game, viewport fully restored\nGUI TEST PASSED')
        sys.stdout.flush()
        os._exit(0)
    except Exception:
        fail()


bpy.app.timers.register(step, first_interval=2.0)
