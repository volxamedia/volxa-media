"""SKYBREAK: a 3D parkour game that runs inside the Blender viewport."""
bl_info = {
    'name': 'SKYBREAK', 'author': 'Volxa Media', 'version': (1, 0, 0), 'blender': (4, 0, 0),
    'location': '3D Viewport > Sidebar (N) > SKYBREAK', 'category': 'Game Engine',
    'description': '100-level momentum parkour game played inside the viewport',
}


def register():
    from . import game
    game.register()


def unregister():
    from . import game
    game.unregister()
