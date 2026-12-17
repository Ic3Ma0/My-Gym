"""Exercise both sides of the historical curl regression with today's checker."""
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess

from catalog import ROOT, ROWS, verify


def run(*args, cwd=ROOT):
    return subprocess.run(args, cwd=cwd, text=True, capture_output=True)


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

for commit in ('572c192', '6cbf434'):
    with TemporaryDirectory() as directory:
        root = Path(directory)
        (root/'assets').mkdir()
        for path in ('lib', 'design', 'assets/muscle-orbit', 'assets/exercise-guides'):
            (root/path).symlink_to(ROOT/path)
        tools = root/'tools/exercise_motion'
        tools.mkdir(parents=True)
        for name in ('catalog.py', 'check.js', 'form-check.js'):
            (tools/name).write_bytes((Path(__file__).parent/name).read_bytes())
        models = root/'assets/bench-motion'
        models.mkdir()
        for name in ('three', 'motion', 'legs', 'grip', 'equipment', 'rig', 'scene'):
            path = models/(name+'.js')
            path.write_bytes(subprocess.check_output(
                ['git', 'show', f'{commit}:{path.relative_to(root)}'], cwd=ROOT))
        result = run('node', tools/'check.js', '曲杆弯举', cwd=root)
        if commit == '572c192':
            assert result.returncode == 1 and all(reason in result.stderr for reason in (
                'collapsed elbow section', 'upper arm excursion')), result.stderr
        else:
            result.check_returncode()
        print(commit, result.stdout.strip(), result.stderr.strip())
