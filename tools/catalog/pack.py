"""Pack only additional good forms. Never write a legacy file."""
import base64,csv,hashlib,json,sys,zlib
from pathlib import Path
src,out=map(Path,sys.argv[1:3])
base=Path('assets/motion-b')
sys.path[:0]=[str(src.resolve()/'motions'),str(Path('tools/motion_b').resolve())]
from shoulder import close_wrists
from thumb import shape_thumbs
from functools import lru_cache

@lru_cache(None)
def packaged_rig(rig):
    dep='rigs/'+rig
    files={dep+ext:(src/'data'/(dep+ext)).read_bytes() for ext in ('.json','.bin')}
    if rig=='body-overhead-male':shape_thumbs(files,dep)
    if rig=='body-overhead-female':close_wrists(files,dep)
    bundled=json.loads((base/(rig+'.js')).read_text()[9:-2])
    assert all(zlib.decompress(base64.b64decode(bundled[k]))==v for k,v in files.items()),rig
    return hashlib.sha256(files[dep+'.bin']).hexdigest()

assert not out.exists()
out.mkdir(parents=True)
rows=list(csv.DictReader(Path('tools/catalog/exercises.tsv').open(),delimiter='\t'))
items=json.loads((src/'data/catalog.json').read_text())
assert [e['id'] for e in rows]==[e['id'] for e in items]
for name in ('LICENSE','PROVENANCE.md','data/equipment/gym3d-LICENSE.txt'):
    assert (src/name).read_bytes()==(base/Path(name).name).read_bytes()
allowed=set(Path(sys.argv[3]).read_text().split()) if len(sys.argv)>3 else None
def save(name,files):
    path=out/(name+'.js')
    assert not (base/path.name).exists() or name.startswith('extra-')
    if path.exists(): return
    packed={key:base64.b64encode(zlib.compress(value,6)).decode() for key,value in files.items()}
    path.write_text('register('+json.dumps(packed)+')\n')
clips={}
for row,item in zip(rows,items):
    if row['equipment']=='沿用原目录':continue
    for sex in ('male','female'):
        code=item['id']+'-'+sex
        if allowed is not None and code not in allowed:continue
        path='clips/'+code+'.bin'
        blob=(src/'data'/path).read_bytes()
        h=json.loads(blob[8:int.from_bytes(blob[4:8],'little')])
        assert h['paths']=={'good':'good'}
        assert hashlib.sha256((src/'data/rigs'/(h['rig']+'.bin')).read_bytes()).hexdigest()==h['rigHash']
        digest=packaged_rig(h['rig'])
        start=int.from_bytes(blob[4:8],'little')
        assert blob[8:start].count(h['rigHash'].encode())==1
        blob=blob[:8]+blob[8:start].replace(h['rigHash'].encode(),digest.encode())+blob[start:]
        deps=[sex,'extra-'+code,h['rig']]
        assert all((base/(key+'.js')).exists() for key in [sex,h['rig']])
        gear={h.get('prop'),h.get('stationary'),*h.get('rigid',[]),*(p[0] for p in h.get('pieces',[]))}
        for name in sorted(gear-{None}):
            files={'equipment/'+name+ext:(src/'data/equipment'/(name+ext)).read_bytes() for ext in ['.json','.bin']}
            old=base/(name+'.js')
            if old.exists():
                bundled=json.loads(old.read_text()[9:-2])
                if all(zlib.decompress(base64.b64decode(bundled[k]))==v for k,v in files.items()):
                    deps.append(name)
                    continue
            save('extra-'+name,files)
            deps.append('extra-'+name)
        save('extra-'+code,{path:blob})
        clips[code]=[[m['share'] for m in item['muscles']],deps]
assert allowed is None or set(clips)==allowed
(out/'extra-index.js').write_text('Object.assign(clips,'+json.dumps(clips,indent=1)+')\n')
print(len(clips),sum(f.stat().st_size for f in out.iterdir()))
