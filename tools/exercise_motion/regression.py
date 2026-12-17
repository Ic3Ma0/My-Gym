"""Historical curl replay and isolated overhead fault injection."""
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess

from catalog import ROOT, ROWS, verify


def run(*args, cwd=ROOT):
    return subprocess.run(args, cwd=cwd, text=True, capture_output=True)


def prepare(root):
    (root/'assets').mkdir()
    for path in ('lib', 'design', 'assets/muscle-orbit', 'assets/exercise-guides'):
        (root/path).symlink_to(ROOT/path)
    tools = root/'tools/exercise_motion'
    tools.mkdir(parents=True)
    for name in ('catalog.py', 'check.js', 'form-check.js'):
        (tools/name).write_bytes((Path(__file__).parent/name).read_bytes())
    models = root/'assets/bench-motion'
    models.mkdir()
    return tools, models


verify()
try:
    ROWS.append(('未标定', 'curl', 'ez', None))
    verify()
except ValueError as error:
    assert 'missing form profile: 未标定' in str(error)
    print('Uncalibrated curl rejected')
else:
    raise AssertionError('accepted an uncalibrated variant')
finally:
    ROWS.pop()

for commit in ('27184e0', 'c7fba7b'):
    with TemporaryDirectory() as directory:
        root = Path(directory)
        tools, models = prepare(root)
        for name in ('three', 'motion', 'legs', 'grip', 'equipment', 'rig', 'scene'):
            path = models/(name+'.js')
            path.write_bytes(subprocess.check_output(
                ['git', 'show', f'{commit}:{path.relative_to(root)}'], cwd=ROOT))
        result = run('node', tools/'check.js', '曲杆弯举', cwd=root)
        if commit == '27184e0':
            assert result.returncode == 1 and all(reason in result.stderr for reason in (
                'collapsed elbow section', 'upper arm excursion')), result.stderr
        else:
            result.check_returncode()
        print(commit, result.stdout.strip(), result.stderr.strip())

# Keep each fault local to a throwaway checkout of the production solver.
# Require the intended failure, not just any exception or stale lookup.
with TemporaryDirectory() as directory:
    root = Path(directory)
    tools, models = prepare(root)
    for source in (ROOT/'assets/bench-motion').glob('*.js'):
        (models/source.name).write_bytes(source.read_bytes())
    bar, bells = '站姿杠铃推举', '坐姿哑铃推举'
    faults = [
        ('引体向上', 'rig', 'hipZ:-.081', 'hipZ:-.051', 'hang face clearance'),
        ('辅助引体向上', 'equipment', 'y-=.04034', 'y-=.06', 'knee pad contact'),
        ('引体向上', 'rig', 'hangFit.half,hangFit.height', '(hangFit.half+.01*t),hangFit.height',
         'moving pull-up grip'),
        (bar, 'rig', '.098-.086', '.067-.055', 'bar face clearance'),
        (bells, 'rig', '.245-.111', '.195-.111', 'dumbbell head clearance'),
        (bells, 'equipment', 'seat+.00068', 'seat-.012', 'seated support'),
        (bar, 'rig', 'rotation=.62*rise', 'rotation=0', 'shoulder elbow coordination'),
        (bar, 'scene', 'seated?1.16:1.49', 'seated?1.16:1.07', 'clipped overhead view'),
        (bar, 'rig', 'b.lower.setFromUnitVectors(u,v).multiply(b.upper)',
         'b.lower.setFromUnitVectors(bend.set(s*.022,-.11,.006).normalize(),v).multiply(bind)',
         'discontinuous surface'),
    ]
    for name, module, original, fault, reason in faults:
        file = models/(module+'.js')
        healthy = file.read_text()
        assert healthy.count(original) == 1, original
        file.write_text(healthy.replace(original, fault))
        result = run('node', tools/'check.js', name, cwd=root)
        file.write_text(healthy)
        assert result.returncode == 1 and reason in result.stderr, (reason, result.stderr)
        print(name, 'rejected:', reason)
