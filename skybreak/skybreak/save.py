"""Progress on disk: one JSON file next to the .blend (or in Blender's config folder)."""
import json
import os
import bpy

DEFAULT = {
    'version': 1, 'unlocked': 1, 'last': 1, 'best': {}, 'gems': [], 'ghosts': {},
    'jacket': 0, 'trail': 0, 'score': {},
    'settings': {'shake': 1.0, 'tilt': 1.0, 'sfx': .8, 'music': .6, 'mouse': 1.0, 'invert': False,
                 'fov': 1.0, 'quality': 2, 'ghost': True, 'all': False},
}


def path():
    folder = os.path.dirname(bpy.data.filepath) if bpy.data.filepath else ''
    if not folder or not os.access(folder, os.W_OK):
        folder = bpy.utils.user_resource('CONFIG') or os.path.expanduser('~')
        os.makedirs(folder, exist_ok=True)
    return os.path.join(folder, 'skybreak_save.json')


def load():
    d = json.loads(json.dumps(DEFAULT))
    try:
        with open(path()) as f:
            raw = json.load(f)
        for k, v in raw.items():
            if k == 'settings' and isinstance(v, dict):
                d[k].update({a: b for a, b in v.items() if a in d[k]})
            elif k in d and isinstance(v, type(d[k])):
                d[k] = v
    except FileNotFoundError:
        pass
    except Exception as e:                       # keep a damaged save instead of losing it
        print('SKYBREAK: save unreadable (%s), starting fresh' % e)
        try:
            os.replace(path(), path() + '.bad')
        except OSError:
            pass
    return d


def store(d):
    try:
        tmp = path() + '.tmp'
        with open(tmp, 'w') as f:
            json.dump(d, f, separators=(',', ':'))
        os.replace(tmp, path())
        return True
    except OSError as e:
        print('SKYBREAK: could not save (%s)' % e)
        return False
