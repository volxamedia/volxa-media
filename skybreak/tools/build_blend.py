"""Build SKYBREAK.blend. Run from a Blender with a window (it lays out the screen):

    blender --factory-startup -P tools/build_blend.py
"""
import os
import sys
import traceback
import bpy

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'SKYBREAK.blend')


def build():
    D = bpy.data
    for o in list(D.objects):
        D.objects.remove(o)
    for c in list(D.collections):
        D.collections.remove(c)
    for m in list(D.meshes):
        D.meshes.remove(m)
    # source goes into the file as text blocks
    src = os.path.join(ROOT, 'skybreak')
    for f in sorted(os.listdir(src)):
        if f.endswith('.py'):
            t = D.texts.new('skybreak/' + f)
            t.write(open(os.path.join(src, f)).read())
            t.cursor_set(0)
    boot = D.texts.new('SKYBREAK_play.py')
    boot.write(open(os.path.join(ROOT, 'tools', 'boot.py')).read())
    boot.cursor_set(0)
    boot.use_module = True               # registers itself when the file opens
    r = D.texts.new('README')
    r.write(open(os.path.join(ROOT, 'CONTROLS.md')).read())
    r.cursor_set(0)
    boot.as_module()
    from skybreak import art, character, game
    if not hasattr(bpy.types, 'SKYBREAK_OT_play'):
        import skybreak
        skybreak.register()
    rig = character.build()
    character.bake_actions(rig)
    for me in character.ghost_meshes(rig):
        me.use_fake_user = True
    game.diorama(rig)
    sc = bpy.context.scene
    sc.name = 'SKYBREAK'
    sc.render.engine = art.eevee_id()
    sc.view_settings.view_transform = 'Standard'
    if hasattr(sc.eevee, 'use_bloom'):
        sc.eevee.use_bloom = True
    cam = D.objects.new('SB_Camera', D.cameras.new('SB_Camera'))
    sc.collection.objects.link(cam)
    cam.location, cam.rotation_euler = (-6.5, -3.2, 2.6), (1.40, 0, -1.10)
    cam.data.lens = 26
    sc.camera = cam


def close_one():
    """Close one side area per timer call; areas must be looked up afresh every time."""
    win = bpy.context.window_manager.windows[0]
    scr = win.screen
    v3d = max((a for a in scr.areas if a.type == 'VIEW_3D'), key=lambda a: a.width * a.height)
    rest = [a for a in scr.areas if a != v3d]
    close_one.tries += 1
    if rest and close_one.tries < 14:
        a = rest[close_one.tries % len(rest)]
        try:
            with bpy.context.temp_override(window=win, screen=scr, area=a):
                bpy.ops.screen.area_close()
        except RuntimeError:
            pass
        return .15
    bpy.app.timers.register(layout, first_interval=.3)
    return None


close_one.tries = 0


def layout():
    v3d = next(a for a in bpy.context.window_manager.windows[0].screen.areas if a.type == 'VIEW_3D')
    sp = v3d.spaces.active
    sp.shading.type = 'MATERIAL'      # Blender never reopens a file in rendered view
    sp.shading.use_scene_lights = sp.shading.use_scene_world = True
    sp.overlay.show_overlays = False
    sp.show_gizmo = False
    sp.show_region_ui = True
    sp.show_region_toolbar = False
    sp.clip_end = 900
    sp.region_3d.view_perspective = 'CAMERA'
    bpy.app.timers.register(step2, first_interval=1.5)


def step2():
    try:
        v3d = next(a for a in bpy.context.window_manager.windows[0].screen.areas if a.type == 'VIEW_3D')
        try:
            next(r for r in v3d.regions if r.type == 'UI').active_panel_category = 'SKYBREAK'
        except Exception:
            pass                          # older versions do not allow choosing the tab
        bpy.context.preferences.filepaths.save_version = 0
        for ob in bpy.context.view_layer.objects:
            ob.select_set(False)
        bpy.ops.outliner.orphans_purge(do_recursive=True)
        bpy.ops.wm.save_as_mainfile(filepath=OUT, compress=True)
        print('SKYBREAK built', OUT, os.path.getsize(OUT) // 1024, 'KB')
    except Exception:
        traceback.print_exc()
    bpy.ops.wm.quit_blender()


def step1():
    try:
        build()
        bpy.app.timers.register(close_one, first_interval=.3)
    except Exception:
        traceback.print_exc()
        bpy.ops.wm.quit_blender()


bpy.app.timers.register(step1, first_interval=1.0)
