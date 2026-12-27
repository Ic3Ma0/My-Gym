"""Audit solved good forms using upstream mesh and hand probes, in an isolated source copy."""
import hashlib,json,sys
from pathlib import Path
from concurrent.futures import ProcessPoolExecutor
src=Path(sys.argv[1]).resolve()
sys.path.insert(0,str(src/'motions'))
from check import check
from hold import dist

def inspect(job):
    key,sex,group=job
    code=key+'-'+sex
    path=src/'data/clips'/(code+'.bin')
    digest=hashlib.sha256(path.read_bytes()).hexdigest()
    _,_,issues=check(job)
    _,_,lo,hi,prop,parts,_=dist((key,sex))
    return dict(code=code,sha=digest,issues=issues,lo=lo.round(1).tolist(),hi=hi.round(1).tolist(),prop=prop,parts=parts)

if __name__=='__main__':
    rows=json.loads(Path(sys.argv[2]).read_text())
    known={line.rsplit(' ',1)[-1] for line in Path('tools/motion_b/ids.txt').read_text().splitlines()}
    known.update(['machine-crunch','kneeling-cable-crunch'])
    jobs=[(e['id'],s,e['set']) for e in rows if e['id'] not in known for s in ('male','female') if (src/'data/clips'/(e['id']+'-'+s+'.bin')).exists()]
    if len(sys.argv)>3:
        done={json.loads(l)['code']:json.loads(l)['sha'] for l in Path(sys.argv[3]).read_text().splitlines()}
        jobs=[j for j in jobs if done.get(j[0]+'-'+j[1])!=hashlib.sha256((src/'data/clips'/(j[0]+'-'+j[1]+'.bin')).read_bytes()).hexdigest()]
    with ProcessPoolExecutor(5) as pool:
        for report in pool.map(inspect,jobs,chunksize=2): print(json.dumps(report),flush=True)
