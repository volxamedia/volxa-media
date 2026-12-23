"""Makes roblox/server/BotNavA.luau and BotNavB.luau: where a bot can go on the ten tag maps. Run after changing Arena or the movement,
then run build_roblox.py again. python3 tools/build_botnav.py"""
import subprocess, sys, tempfile, os
from concurrent.futures import ThreadPoolExecutor
MAPS = 'cage roof yard gravity jungle toys ice lava ship arcade'.split()
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
with tempfile.TemporaryDirectory() as d:
    def one(k):
        r = subprocess.run(['lune', 'run', 'tools/botnav.luau', k, f'{d}/{k}'], cwd=root, capture_output=True, text=True)
        print(r.stdout.strip() or r.stderr[-1500:], flush=True)
        return r.returncode
    with ThreadPoolExecutor(4) as e: codes = list(e.map(one, MAPS))
    if any(codes): sys.exit('some maps have places a bot cannot use')
    for name, keys in (('A', MAPS[:5]), ('B', MAPS[5:])):
        body = ''.join(f'\t{k} = "{open(f"{d}/{k}").read()}",\n' for k in keys)
        open(f'{root}/roblox/server/BotNav{name}.luau', 'w').write('--!nocheck\n-- Made by tools/botnav.luau: places and movement links on the 1v1 tag maps. Do not edit by hand.\nreturn {\n' + body + '}\n')
        print(name, len(body), 'characters')
