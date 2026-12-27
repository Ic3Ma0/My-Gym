"""Build the slider's other stops with the pinned solver, in a new directory."""
import os
from pathlib import Path
import shutil
import subprocess
import sys

source, dest = map(Path, sys.argv[1:])
motions = dest / 'motions'
shutil.copytree(source / 'motions', motions, ignore=shutil.ignore_patterns('sets','gym','__pycache__'))
(motions / 'sets').mkdir()
for name in ['a_squat','c_legs','d_hinge','e_glutes','f_bench','g_push','h_press','i_raise','k_rows']:
    shutil.copy(source / 'motions/sets' / (name+'.py'), motions / 'sets')
# No machine substitution at intermediate inclines. Use Gear.bench's fitted
# pad and rack even at 5 degrees (upstream snaps shallow angles to flat).
gear = motions / 'gear.py'
gear.write_text(gear.read_text().replace('flat = n[1] > .985', 'flat = False'))
with (motions / 'sets/f_bench.py').open('a') as f:
    f.write("""
for a in (5, 10, 15, 20, 25, 35, 40, 45):
    bar_press('Barbell Press ' + str(a), INC, a, low=-.155 + .055*a/30)
    db_press('Dumbbell Press ' + str(a), INC, a, low=(.235, -.12 + .03*a/30, .11))
""")
# Move each upper arm slightly outward for clearance through both steps.
lunge = (source / 'motions/sets/b_lunge.py').read_text()
line = next(line for line in lunge.splitlines() if line.startswith("lunge('Dumbbell Alternating Forward Lunge'"))
(motions / 'sets/b_lunge.py').write_text(lunge.replace(line, line.replace('HANG', 'dict(HANG, u=(.32, -1, .02))')))
# Resolve clearance in the authored pose targets before solving and skinning.
def adjust(name, old, new):
    path = motions / 'sets' / (name+'.py')
    text = path.read_text()
    assert old in text
    path.write_text(text.replace(old,new,1))

adjust('a_squat','G = {**FEET, **GOBLET}', 'G = {**FEET, **GOBLET, "h":(-.130,-.13,.295)}')
adjust('f_bench','bar=(low, -.004)', 'bar=(low, -.023)')
adjust('h_press','bar=(.03, .040)', 'bar=(.03, .16)')
adjust('h_press','h=(.145, .10, .07)', 'h=(.21, .115, .07)')
adjust('i_raise','u=(.17, -1, .05)', 'u=(.29, -1, .05)')
adjust('k_rows','top=(-.24, .170)', 'top=(-.24, .23)')
data = dest / 'data'
(data / 'clips').mkdir(parents=True)
(data / 'equipment').mkdir()
# Both rigs need clearance during supination, not just at the endpoints.
# Keep the elbow flexion, load, grip offsets, timing and shoulder height.
curl = (source / 'motions/sets/c_pull.py').read_text()
(motions / 'sets/c_pull.py').write_text(curl
    .replace('u=(.16,', 'u=(.365,')
    .replace('u=(.13,', 'u=(.30,')
    .replace('el=(-.16,', 'el=(-.48,')
    .replace('tw=70', 'tw=80'))
for pattern in ['equipment/gym-held-bar-heavy.*','equipment/gym-held-dumbbell.*','rigs/body-grip-*','rigs/body-overhead-*','equipment/bar.*','equipment/goblet-kettlebell.*']:
    for path in (source/'data').glob(pattern):
        (data/path.parent.name).mkdir(exist_ok=True)
        shutil.copy(path,data/path.parent.name)
# Reuse the pinned, already oriented meshes rather than the raw gym3d originals.
with (motions / 'lib.py').open('a') as f:
    f.write("\nfor prop in ['bar','goblet-kettlebell']:\n    HELD[prop] = lambda name=prop: shapes.load(name)\n")
ids = [f'{kind}-press-{a}' for kind in ['barbell','dumbbell'] for a in range(5,46,5) if a != 30]
ids.extend(['barbell-bench-press', 'barbell-incline-bench-press', 'barbell-overhead-press', 'dumbbell-seated-overhead-press', 'dumbbell-lateral-raise', 'barbell-bent-over-row-overhand', 'kettlebell-goblet-squat'])
subprocess.run([sys.executable,'-Werror::RuntimeWarning','motions/build.py','dumbbell-curl','dumbbell-alternating-forward-lunge',*ids],cwd=dest,env=dict(os.environ,GOOD='1'),check=True)
assert len(list((data/'clips').glob('*.bin'))) == 50

# The solver's generic bench has a different height and tilt. Transfer only
# the solved arms and bar in chest coordinates onto the original bench pose.
import json
import numpy as np

def decode(blob, key, shape):
    start = int.from_bytes(blob[4:8], 'little')
    header = json.loads(blob[8:start])
    offset, size = header['layout'][key]
    return np.frombuffer(blob, '<f4', size//4, start+offset).reshape(shape)

for key in ['barbell-bench-press','barbell-incline-bench-press','dumbbell-seated-overhead-press']:
    path = Path('data/clips') / (key+'-female.bin')
    original = bytearray((source/path).read_bytes())
    solved = (dest/path).read_bytes()
    old, new = (decode(x,'good',(-1,19,3,4)) for x in (original,solved))
    rotation = old[:,1,:,:3] @ new[:,1,:,:3].transpose(0,2,1)
    shift = old[:,1,:,3] - (rotation @ new[:,1,:,3:4]).squeeze(-1)
    for arm in [slice(6,11),slice(14,19)]:
        old[:,arm] = rotation[:,None] @ new[:,arm]
        old[:,arm,:,3] += shift[:,None]
    if key.startswith('barbell'):
        bar = decode(solved,'goodBar',(-1,3,1))
        decode(original,'goodBar',(-1,3))[:] = (rotation @ bar).squeeze(-1) + shift
    assert np.isfinite(old).all()
    (dest/path).write_bytes(original)
