"""Inspect left and right stance feet separately for every upstream slide alert."""
import sys,json
from pathlib import Path
import numpy as np
from functools import lru_cache

@lru_cache(8)
def load_rig(name):
    from rig import Rig
    return Rig(name)

def stance(src,code):
    sys.path.insert(0,str(src.resolve()/'motions'))
    from check import read
    sys.path.pop(0)
    h,a=read(src/'data/clips'/(code+'.bin'))
    rig=load_rig(h['rig'])
    M=a('good').reshape(-1,len(rig.joints),3,4)
    own=np.array(rig.joints)[rig.weight.argmax(1)]
    indices=[np.where(own=='foot'+s)[0][::7] for s in 'LR']
    pts=np.array([rig.pose(m)[np.concatenate(indices)] for m in M])
    result=[]
    for q in np.split(pts,[len(indices[0])],axis=1):
        d=q[:,:,1]<.006
        step=np.linalg.norm((q[1:]-q[:-1])[...,[0,2]],axis=-1)
        result.append([round(1000*np.where(d[1:]&d[:-1],step,0).max(),2),int(d.any(axis=1).sum()),len(q)])
    return result

if __name__=='__main__':
    root=Path(sys.argv[1]).resolve()
    reports={r['code']:r for f in sys.argv[2:] for r in map(json.loads,open(f))}
    for code,r in reports.items():
        if any(w.startswith('feet ') for w in r['issues']):
            print(json.dumps([code,*stance(root,code)]),flush=True)

def verify_support(code, report, travel):
    """Validate every rendered frame before allowing horizontal foot travel."""
    key, sex = code.rsplit('-', 1)
    frames = report['frames']
    contacts = [c for _, c in report['contacts']]
    if travel == 'slider':
        sides = {'single-leg-slider-leg-curl':'R', 'slider-adductor-slide':'R',
                 'towel-slide-leg-curl':'LR', 'body-saw':'LR'}[key]
        assert frames == {'body-saw':102, 'slider-adductor-slide':114}.get(key,120)
        assert set(report['support']) == set(sides), code
        for k, pad in zip(sides, contacts[-len(sides):], strict=True):
            # BVH intersection with this particular disk checks lateral overlap.
            assert pad == {'foot'+k:frames}, (code,k,pad)
            gap = report['support'][k]
            assert -2 <= gap['min'] <= gap['max'] <= 1, (code,k,gap)
    if key == 'suspension-body-saw':
        assert frames == 102
        for k,i in [('L',4),('R',8)]:
            assert contacts[i].get('foot'+k) == frames, code
            for j in (i-2,i-1):
                assert report['links'].get(f'{j}-{i}') == frames, code
    if key == 'dumbbell-halo':
        assert frames == 114
        for k in 'LR':
            assert report['support'][k]['max'] <= (42 if sex=='female' else 55), (code,k)
        assert contacts[1:] == [{},{}], code
