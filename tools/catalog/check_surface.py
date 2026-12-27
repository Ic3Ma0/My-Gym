"""Gate the full bundled-solver report, including the last-to-first step."""
import json
from pathlib import Path
import sys


def issues(row):
    key = row['key']
    if min(v[0] for v in row['min']) < -3:
        yield 'foot below ground'
    if row['local'][0] > 40:
        yield 'abrupt local deformation'
    name = key.rsplit('-', 1)[0]
    if name == 'single-leg-slider-leg-curl' and row['min'][0][0] < 1:
        yield 'raised leg grounded'
    if name in {'dumbbell-halo','band-shoulder-dislocates','broomstick-pass-throughs'}:
        if row['shoulder'][0] > 22:
            yield 'chest acceleration'
        if row['seam'] > 14:
            yield 'loop seam'


def check(paths):
    base = Path('assets/motion-b')
    old = json.loads((base/'catalog.js').read_text().split('=',1)[1])
    extra = json.loads((base/'extra-index.js').read_text()[20:-2])
    rows = [json.loads(line) for file in paths for line in Path(file).read_text().splitlines()]
    assert len(rows) == len(old)+len(extra)
    assert {r['key'] for r in rows} == set(old)|set(extra)
    errors = {r['key']: list(issues(r)) for r in rows if any(issues(r))}
    for key, reasons in sorted(errors.items()):
        print(key, ', '.join(reasons))
    print(len(rows), 'clips', sum(r['n'] for r in rows), 'frames', len(errors), 'flagged')
    return bool(errors)


if __name__ == '__main__':
    sys.exit(check(sys.argv[1:]))
