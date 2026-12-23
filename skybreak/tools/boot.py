"""SKYBREAK launcher, stored in the .blend as a self-registering text block.

It turns the "skybreak/*.py" text blocks into an importable package and registers the game.
If Blender blocked scripts when opening the file, press Allow Execution, or open this text
in the Text Editor and press Run Script.
"""
import importlib.abc
import importlib.util
import sys
import bpy

PKG = 'skybreak'


class TextFinder(importlib.abc.MetaPathFinder, importlib.abc.Loader):
    """Import modules straight from this file's text blocks."""

    def find_spec(self, name, path=None, target=None):
        t = self.text(name)
        return importlib.util.spec_from_loader(name, self, is_package=name == PKG) if t else None

    @staticmethod
    def text(name):
        if name == PKG:
            return bpy.data.texts.get(PKG + '/__init__.py')
        if name.startswith(PKG + '.'):
            return bpy.data.texts.get('%s/%s.py' % (PKG, name[len(PKG) + 1:]))
        return None

    def create_module(self, spec):
        return None

    def exec_module(self, module):
        t = self.text(module.__name__)
        exec(compile(t.as_string(), t.name, 'exec'), module.__dict__)


def register():
    old = sys.modules.get(PKG)
    if old:
        try:
            old.unregister()
        except Exception:
            pass
    for m in [m for m in sys.modules if m == PKG or m.startswith(PKG + '.')]:
        del sys.modules[m]
    sys.meta_path[:] = [f for f in sys.meta_path if type(f).__name__ != 'TextFinder']
    sys.meta_path.insert(0, TextFinder())
    import skybreak
    skybreak.register()


def unregister():
    if PKG in sys.modules:
        sys.modules[PKG].unregister()


if __name__ in ('__main__', 'SKYBREAK_play.py', 'SKYBREAK_play'):
    register()
