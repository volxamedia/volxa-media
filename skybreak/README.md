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

## Phone, tablet, console and desktop browser

Blender does not run on phones or consoles, so `web/` holds the same game for the browser: the same 100 levels,
movement, runner, music and sounds, with touch buttons, controllers and keyboard.

- Put the `web/` folder on any https web host and open its address. To try it here: `python3 -m http.server -d web`,
  then http://localhost:8000. Opening `index.html` as a file does not work.
- Phone: add it to the Home Screen for full screen and offline play. Xbox: open the address in Microsoft Edge.
- Its movement is not rewritten by hand: `tools/build_web.py` converts `physics.py` and the level art to JavaScript.
  Run it after changing the game (add `--assets` with the `bpy` module installed if the runner or audio changed).
- `tools/test_web.py` replays all 100 levels in both versions. `tools/test_web_play.js` plays with keyboard, touch and gamepad.
- A store release for PlayStation, Switch or Xbox needs a native port, a developer licence and a dev kit from the maker.
