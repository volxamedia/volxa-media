# SKYBREAK

A 100-level parkour game that runs inside the Blender viewport.

**Play:** open `SKYBREAK.blend`, press N over the 3D view if the sidebar is closed, open the SKYBREAK tab,
press **Play SKYBREAK**. If Blender asks about scripts, choose *Allow Execution*. Controls: `CONTROLS.md`.

| Folder | What |
|---|---|
| `skybreak/` | The game. `levels.py` is the 100-level table, `physics.py` the movement |
| `tools/bake.py` | Measures and fixes every level, writes `skybreak/baked.py` |
| `tools/test_levels.py` | Checks every jump, checkpoint and finish. Plain Python |
| `tools/test_blender.py`, `test_gui.py`, `test_keys.py` | The same game checked inside Blender |
| `tools/build_blend.py` | Rebuilds `SKYBREAK.blend` from the source |

Progress is saved to `skybreak_save.json` next to the .blend.
