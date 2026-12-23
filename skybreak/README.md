# SKYBREAK

A 100-level parkour game that runs inside the Blender viewport, with a browser version and a Roblox version.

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

## Roblox

`roblox/SKYBREAK.rbxl` is the whole game as a Roblox place: all 100 levels, for computer, phone, tablet, controller and console.

1. Open it in Roblox Studio and press **Play**. The place looks empty until then: each level is built when it loads.
2. To put it online: **File > Publish to Roblox As**, and pick a new experience. It stays private until you change that.
3. Saving works in the published game. For saving inside Studio too, turn on *Studio Access to API Services* in the
   experience's security settings.
4. Sound: until the two files in `roblox/audio/` are uploaded, the game uses Roblox's built-in effects and has no music.
   Upload them as audio, put their ids in the `ReplicatedStorage > Skybreak > Config` script, and allow the experience to use them.

`tools/build_roblox.py` makes the place file. It converts the movement, level art and poses from the Python source to Luau
(`roblox/gen/`) and adds the hand-written scripts in `roblox/src/`. `tools/test_roblox.py` plays all 100 levels in those scripts
against a stand-in for Roblox (`tools/fake_roblox.luau`). It cannot check real graphics, sound or frame rate. Both need `lune`.
