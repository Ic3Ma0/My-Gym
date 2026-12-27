"""Pack selected good forms from f28f0b3bc43bdb826dd366a48aceba1b00261d20.
Run from the Flutter root with the upstream, generated and node_modules paths.
"""
import base64
import hashlib
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile
import zlib

from shoulder import close_wrists, fit_handles
from thumb import shape_thumbs

src, generated, modules = (Path(p).resolve() for p in sys.argv[1:])
sys.path.insert(0, str(src / 'motions'))
out = Path('assets/motion-b')
mapping = dict(line.rsplit(' ',1) for line in Path('tools/motion_b/ids.txt').read_text().splitlines())
guides = json.loads(Path('assets/exercise-guides/guides.json').read_text())
assert set(mapping) == {x['name'] for x in guides}
for path in ['LICENSE','PROVENANCE.md','data/equipment/gym3d-LICENSE.txt']:
    shutil.copy(src/path, out/Path(path).name)
shutil.copy(modules/'three/LICENSE',out/'THREE-LICENSE.txt')
# Like MotionLab, turn local files into Blob URLs. Load only the requested
# clip's dependencies. WKWebView cannot fetch arbitrary file:// siblings.
with tempfile.TemporaryDirectory() as temp:
    player = Path(temp)/'player'
    shutil.copytree(src/'web/src/player',player)
    with (player/'index.ts').open('a') as index:
        index.write("\nexport { unzlibSync } from 'three/addons/libs/fflate.module.js'\n")
    asset = player/'asset.ts'
    asset.write_text(asset.read_text().replace('fetch(url,','fetch(localURL(url),').replace(
        'return `${this.base}/skins/${sex}.jpg`','return localURL(`${this.base}/skins/${sex}.jpg`)'))
    subprocess.run([modules/'.bin/esbuild',player/'index.ts','--bundle','--minify',
                    '--global-name=Motion','--outfile='+str(out/'engine.js')],
                   check=True,env=dict(os.environ,NODE_PATH=str(modules)))

# Strip trailing blanks in Three's embedded GLSL before checking in the bundle.
engine = out/'engine.js'
bundle = '\n'.join(line.rstrip(' \t') for line in engine.read_text().split('\n'))
# Three 0.170.0 generateUUID: keep its version/variant masks and formatting.
# Fail if a new bundler or upstream version changes the pinned initializer.
uuid_words = ('let i=Math.random()*4294967295|0,t=Math.random()*4294967295|0,'
              'e=Math.random()*4294967295|0,n=Math.random()*4294967295|0;')
if bundle.count(uuid_words) != 1:
    raise ValueError('Expected exactly one Three.js UUID initializer')
engine.write_text(bundle.replace(
    uuid_words, 'let [i,t,e,n]=crypto.getRandomValues(new Uint32Array(4));'))

def compact(h,raw):
    # Keep the original correct-form buffers byte-for-byte, omit wrong forms.
    data = bytearray()
    layout = {}
    for key,(off,n) in h['layout'].items():
        if key in ['depth','faces','good','goodBar','goodParts','goodRigid']:
            layout[key] = [len(data),n]
            data.extend(raw[off:off+n])
            data.extend(bytes(-len(data)%4))
    for key in ['guides','offsets','timings','overheadSwitch']:
        h.pop(key,None)
    h.update(paths={'good':'good'},layout=layout)
    head = json.dumps(h,separators=(',',':')).encode()
    start = (len(head)+23)//16*16
    return b'TTF1'+struct.pack('<I',start)+head.ljust(start-8)+data

def fit_calf_pads(header, raw, female):
    # Upstream's surface probe picked the temples on the female rig.
    # Seat each 100 x 85 mm cushion on the outer shoulder, using the
    # moving end of its own strut as the reference for every keyframe.
    offset, length = header['layout']['goodParts']
    assert length == 43 * 6 * 6 * 4
    data = bytearray(raw)
    mount = header["pieces"][0][3] - .010
    for row in range(offset, offset+length, 6*24):
        for side, sign in [(0,-1),(2,1)]:
            pad = row + side*24
            x,y,z = struct.unpack_from('<3f', data, pad+24)
            if female:
                assert .110 < sign*x < .112
                center = sign*.188
                struct.pack_into('<f', data, pad+24, sign*.143)
                struct.pack_into('<f', data, row+(4+side//2)*24+12, sign*.143)
                struct.pack_into('<6f', data, pad, center,y-.035,z-.200, center,y-.035,z+.020)
            # Both rails pivot on a crossmember through the tower upright.
            struct.pack_into('<f', data, pad+24+20, mount)
    # The original rubber grips were baked into the stationary foot block.
    # Move them with the hand levers, retaining the 120 x 30 mm cylinders.
    motion = bytearray()
    for row in range(offset, offset+length, 6*24):
        motion.extend(data[row:row+144])
        for handle in (4,5):
            x,y,z = struct.unpack_from('<3f',data,row+handle*24)
            motion.extend(struct.pack('<6f',x-.06,y,z,x+.06,y,z))
    header['parts'].extend([[0,.03,.03,3159355]]*2)
    height = struct.unpack_from('<f',data,offset+24+16)[0]
    header['parts'].append([1,.065,.065,12239298,-.18,height,mount,.18,height,mount])
    header['layout']['goodParts'] = [len(data),len(motion)]
    data.extend(motion)
    return data

# Zero-based (weight plate, lever) pairs in the pinned goodParts buffer.
hubs = {
    'machine-hip-thrust': [(3,1),(6,4)],
    'machine-seated-calf-raise': [(5,1),(6,3)],
    'glute-kickback-machine': [(3,1)],
}

def add_hubs(header,raw,pairs):
    offset,length = header['layout']['goodParts']
    stride = 24*len(header['parts'])
    assert length % stride == 0
    motion = bytearray()
    for row in range(offset,offset+length,stride):
        motion.extend(raw[row:row+stride])
        for plate,lever in pairs:
            x,y,z = struct.unpack_from('<3f',raw,row+plate*24)
            a,b,c,_,e,f = struct.unpack_from('<6f',raw,row+lever*24)
            # Join the inner plate face to the nearest point on its lever.
            t = ((y-b)*(e-b)+(z-c)*(f-c))/((e-b)**2+(f-c)**2)
            assert 0<t<1 and abs(x)>abs(a)
            motion.extend(struct.pack('<6f',a,b+t*(e-b),c+t*(f-c),x*1.025,y,z))
    header['parts'].extend([[0,.032,.032,12239298]]*len(pairs))
    header['layout']['goodParts'] = [len(raw),len(motion)]
    return raw+motion

def foot_block(files, dep):
    meta = json.loads(files[dep+'.json'])
    assert meta['counts'] == [900,864] and meta['colors'][1] == 3159355
    meta['counts'] = meta['counts'][:1]
    meta['colors'] = meta['colors'][:1]
    start,_ = meta['layout']['indices']
    meta['layout']['indices'][1] = 900*2
    files[dep+'.json'] = json.dumps(meta).encode()
    files[dep+'.bin'] = files[dep+'.bin'][:start+900*2]

packed = {}
def save(name,files):
    if name in packed: return
    packed[name] = True
    bundle = {path:base64.b64encode(zlib.compress(data,6)).decode() for path,data in files.items()}
    (out/(name+'.js')).write_text('register('+json.dumps(bundle)+')\n')

exceptions = dict(line.split() for line in Path('tools/motion_b/exceptions.txt').read_text().splitlines())
assert set(exceptions) <= set(mapping.values())
rebuilt = {'dumbbell-curl','dumbbell-alternating-forward-lunge',
           'barbell-bench-press', 'barbell-incline-bench-press', 'barbell-overhead-press', 'dumbbell-seated-overhead-press', 'dumbbell-lateral-raise', 'barbell-bent-over-row-overhand', 'kettlebell-goblet-squat'}
# Leave unaffected source clips and equipment byte-identical.
original = {
    'male': {'barbell-bench-press','barbell-incline-bench-press','dumbbell-lateral-raise'},
    'female': {'barbell-bent-over-row-overhand','kettlebell-goblet-squat'},
}
clips = {}
for folder in (src,generated):
    for item in json.loads((folder/'data/catalog.json').read_text()):
        key = item['id']
        if folder == src and key not in mapping.values(): continue
        if folder == generated and not ('-press-' in key or key in rebuilt): continue
        for sex in ['male','female']:
            if key in rebuilt and (folder == src) != (key in original[sex]): continue
            code = key+'-'+sex
            if exceptions.get(key) in ('both',sex): continue
            path = 'clips/'+code+'.bin'
            data = (folder/'data'/path).read_bytes()
            start = struct.unpack('<I',data[4:8])[0]
            h = json.loads(data[8:start])
            rig = 'rigs/'+h['rig']
            assert hashlib.sha256((src/'data'/(rig+'.bin')).read_bytes()).hexdigest()==h['rigHash']
            equipment = {h.get('prop'),h.get('stationary'),*h.get('rigid',[]),*(p[0] for p in h.get('pieces',[]))}
            deps = [rig]+['equipment/'+e for e in sorted(equipment-{None})]
            for dep in deps:
                root = src if (src/'data'/(dep+'.bin')).exists() else folder
                files = {dep+ext:(root/'data'/(dep+ext)).read_bytes() for ext in ['.json','.bin']}
                if dep == 'rigs/body-overhead-male':
                    shape_thumbs(files, dep)
                    h['rigHash'] = hashlib.sha256(files[dep+'.bin']).hexdigest()
                if dep == 'rigs/body-overhead-female':
                    close_wrists(files,dep)
                    h['rigHash'] = hashlib.sha256(files[dep+'.bin']).hexdigest()
                if dep in ('equipment/set-ca64ef3e8e5f','equipment/set-0b887743a249'):
                    foot_block(files,dep)
                save(dep.split('/')[1],files)
            skin = 'skins/'+sex+'.jpg'
            save(sex,{skin:(src/'data'/skin).read_bytes()})
            raw = data[start:]
            if key == 'selectorized-overhead-press-machine':
                raw = fit_handles(h,raw)
            if key == 'standing-calf-raise-machine':
                raw = fit_calf_pads(h,raw,sex=='female')
            if code == 'glute-kickback-machine-male':
                sys.path.insert(0,str(Path('tools/catalog').resolve()))
                from ground import kickback
                raw = kickback(h,raw)
            if key in hubs:
                raw = add_hubs(h,raw,hubs[key])
            save(code,{path:compact(h,raw)})
            clips[code] = [[x['share'] for x in item['muscles']],[sex,code,*[x.split('/')[1] for x in deps]]]
(out/'catalog.js').write_text('const clips='+json.dumps(clips,indent=1)+'\n')
Path('lib/motion_clips.dart').write_text('// Generated by tools/motion_b/pack.py\nconst motionClips = {\n'+''.join(
    f"  '{name}': '{id}',\n" for name,id in mapping.items() if id!='-')+'};\n')

with Path('lib/motion_clips.dart').open('a') as dart:
    dart.write('\nconst motionExceptions = {\n')
    for name,key in mapping.items():
        if key in exceptions:
            dart.write(f"  '{name}': '{exceptions[key]}',\n")
    dart.write('};\n')
