"""Plays with real key presses in a real Blender window (needs xdotool; use a virtual display).

    blender -y SKYBREAK.blend -P tools/test_keys.py -- OUTDIR
"""
import os
import subprocess
import sys
import traceback
import bpy

OUT = sys.argv[sys.argv.index('--') + 1]
bpy.context.preferences.view.show_splash = False


def x(*a):
    subprocess.run(['xdotool', *map(str, a)], check=True)


def shot(name):
    subprocess.run(['import', '-window', 'root', os.path.join(OUT, name + '.png')], check=True)


def script(g):
    """Yields the seconds to wait; checks what the keys did in between."""
    from skybreak import game, save
    p = lambda: g.pl
    assert g.screen == 'menu'
    g.vp.quality(0)
    x('key', 'Return'); yield 1.5
    assert g.screen == 'play' and g.lv.n == 1, 'Enter did not start level 1'
    assert g.captured
    x0 = p().x
    x('keydown', 'Shift_L'); x('keydown', 'w'); yield 1.5
    assert p().speed > 7, 'W + Shift did not run: %.1f' % p().speed
    x('keyup', 'w'); yield 1.2
    assert p().speed < 1, 'letting go of W did not stop'
    yaw = g.yaw
    x('mousemove_relative', '--', 90, 0); yield .6
    assert abs(g.yaw - yaw) > .05, 'mouse did not turn the camera'
    seen = []
    old = g.on_event
    g.on_event = lambda name, *a: (seen.append(name), old(name, *a))
    x('key', 'r'); yield 1.0
    assert abs(p().x - x0) < 1 and abs(g.yaw - p().yaw) < .3, 'R did not return to the checkpoint facing forward'
    x('keydown', 'space'); yield .25
    x('keyup', 'space'); yield .15
    x('key', 'space'); yield .15
    x('key', '1'); yield 1.6
    assert 'jump' in seen and 'djump' in seen, 'space: %s' % seen
    assert 'trickstart' in seen, 'key 1: %s' % seen
    x('keydown', 'w'); yield .9
    x('keydown', 'Control_L'); yield .4
    assert 'slide' in seen, 'ctrl: %s' % seen
    x('keyup', 'Control_L'); x('keyup', 'w'); yield .3
    x('key', 'p'); yield .8
    assert g.screen == 'pause' and not g.captured, 'P did not pause'
    t = p().time; shot('keys_pause'); yield .5
    assert p().time == t, 'the clock runs while paused'
    x('key', 'p'); yield .6
    assert g.screen == 'play'
    # walk off the edge: back alive at the checkpoint
    d = p().deaths
    x('keydown', 's'); yield 4.5
    x('keyup', 's'); yield 1.2
    assert p().deaths > d and p().dead <= 0, 'fall and respawn'
    # finish for real: put the runner in front of the gate and run in
    f = g.world.finish
    p().cp = len(g.lv.cps) - 1
    p().x, p().y, p().z = f[0] - 5, f[1], f[2] + 1.2
    p().vx = p().vy = p().vu = 0
    g.yaw = 0.0
    x('keydown', 'w'); yield 2.5
    x('keyup', 'w'); yield 1
    assert g.screen == 'results', 'finish gate: %s at %s, finish %s' % (g.screen, (p().x, p().y, p().z), f)
    shot('keys_results')
    d = save.load()
    assert d['unlocked'] == 2 and '1' in d['best'], 'progress was not written'
    # every menu screen draws and every button can be reached
    for s in ('menu', 'levels', 'settings', 'custom', 'controls'):
        g.go(s); yield .6
        shot('keys_' + s)
        assert g.ui.buttons, s + ' has no buttons'
        x('key', 'Down'); yield .3
    g.go('levels'); yield .5
    b = next(b for b in g.ui.buttons if b[5] and str(b[0]) not in ('back', 'menu'))
    r = g.region()
    x('mousemove', int(r.x + b[1] + b[3] / 2), int(bpy.context.window_manager.windows[0].height - r.y - b[2] - b[4] / 2)); yield .5
    x('click', 1); yield 1.0
    print('clicking %r leads to: %s' % (b[0], g.screen))
    g.play(1); yield .7
    assert g.ghost_data, 'no ghost of the best run'
    x('keyup', 'Shift_L'); x('key', 'Escape'); yield 1.5
    assert game.GAME is None, 'Esc in the middle of a run'


def main():
    global RUN
    try:
        from skybreak import game
        if RUN is None:
            w = bpy.context.window_manager.windows[0]
            a = next(a for a in w.screen.areas if a.type == 'VIEW_3D')
            with bpy.context.temp_override(window=w, area=a, region=next(r for r in a.regions if r.type == 'WINDOW')):
                bpy.ops.skybreak.play('INVOKE_DEFAULT')
            x('mousemove', 700, 400)
            RUN = script(game.GAME)
            return 1.0
        if game.GAME and game.GAME.error:
            raise RuntimeError(game.GAME.error)
        return next(RUN)
    except StopIteration:
        print('KEY TEST PASSED'); code = 0
    except Exception:
        traceback.print_exc(); print('KEY TEST FAILED'); code = 1
    sys.stdout.flush()
    os._exit(code)


RUN = None
bpy.app.timers.register(main, first_interval=2.0)
