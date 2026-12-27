"""Join each hash-bound upstream audit to the offline renderer's per-frame report."""
import csv,hashlib,json,sys
from pathlib import Path
from support import stance, verify_support

src,output,thumbs=map(Path,sys.argv[1:4])
output.mkdir(parents=True,exist_ok=True)
rows=list(csv.DictReader(Path('tools/catalog/exercises.tsv').open(),delimiter='\t'))
contracts={row['id']:row for row in csv.DictReader(Path('tools/catalog/contacts.tsv').open(),delimiter='\t')}
reports={}
render={}
for file in sys.argv[4:]:
    for line in Path(file).read_text().splitlines():
        x=json.loads(line)
        (reports if 'sha' in x else render)[x['code']]=x

# Fixed mesh order in the pinned offline renderer: grips, connected edges,
# load-bearing pads. Verify the entire interpolated cycle.
attachments={
    'reverse-hack-squat': ([(10,'L'),(13,'R')], '0-5 1-8 1-11 1-14 2-8 2-9 3-11 3-12 5-14 9-10 12-13', [(2,'L'),(3,'R')]),
    'standing-calf-raise-machine-shrug': ([(7,'L'),(8,'R')], '1-2 3-4 2-5 4-6 2-9 4-9 9-10 5-7 6-8', [(1,'L'),(3,'R')]),
    'machine-lat-pullover': ([(9,'L'),(9,'R')], '0-1 0-5 1-2 2-3 3-4 4-9 5-6 6-7 7-8 8-9', [(2,'L'),(6,'R')]),
    'dumbbell-halo': ([(0,'L'),(0,'R')], '0-1 0-2', []),
    'broomstick-pass-throughs': ([(0,'L'),(0,'R')], '', []),
    'band-shoulder-dislocates': ([(1,'L'),(2,'R')], '0-1 0-2', []),
    **{name: ([(1,'L'),(5,'R')], '0-4 0-8 1-2 1-3 2-4 3-4 5-6 5-7 6-8 7-8', []) for name in
       ('suspension-standing-triceps-extension','suspension-kneeling-triceps-extension')}
}

def assess(code):
    x=reports[code]
    blob=(src/'data/clips'/(code+'.bin')).read_bytes()
    assert hashlib.sha256(blob).hexdigest()==x['sha']
    h=json.loads(blob[8:int.from_bytes(blob[4:8],'little')])
    if code not in render:return 'pending'
    r=render[code]
    if 'error' in r:return 'load error'
    assert (thumbs/(code+'.webp')).stat().st_size>200
    issues=list(x['issues'])
    key=code.rsplit('-',1)[0]
    rule=contracts.get(key,{})
    travel=rule.get('travel','-')
    verify_support(code,r,travel)
    if travel=='right' and any(a.startswith('feet ') for a in issues):
        _,(drift,contact,total)=stance(src,code)
        assert contact==total and drift<=1,(code,drift,contact,total)
    if travel!='-':
        issues=[a for a in issues if not a.startswith('feet ')]
    frames=r['frames']
    props=[g for prop,g in r['contacts'] if prop]
    if h.get('prop'):
        hands=(h.get('propJoints') if key!='kettlebell-swing' else None) or ['gripL','gripR']
        if not props or any(not any(p.get(k)==frames for p in props) for k in hands):
            issues.append('free weight grip incomplete')
        for p in props:
            crossed=sorted(set(p)-set(hands)-set(rule.get('support','-').split(',')))
            if crossed:issues.append('free weight contact '+','.join(crossed))
    contacts=[c for _,c in r['contacts']]
    required=rule.get('hands','-')
    if 'gym-smith-machine-1' in h.get('rigid',[]):
        # The carriage is the first rigid attachment. Do not count touching
        # a bench, a cable or the frame as holding the bar.
        contacts=[contacts[-len(h['rigid'])]]
        if 'head' in contacts[0]:issues.append('head contact with Smith bar')
        if required=='-':required='LR'
    if required!='-':
        for side in required:
            if x['hi']['LR'.index(side)]>20:issues.append('hand gap >20 mm '+side)
            if not any(c.get('grip'+side)==frames for c in contacts):
                issues.append('handle contact incomplete '+side)
    if key in attachments:
        grips,links,pads=attachments[key]
        for index,side in grips:
            assert contacts[index].get('grip'+side)==frames,code
        for edge in links.split():
            assert r['links'].get(edge)==frames,(code,edge)
        for index,side in pads:
            joints=['fore0'+side,'fore1'+side] if key=='machine-lat-pullover' else ['upper'+side,'chest']
            assert any(contacts[index].get(j)==frames for j in joints),code
        assert all(gap is None or gap>.19 for gap in r['heads']),code
        if key in {'broomstick-pass-throughs','band-shoulder-dislocates','dumbbell-halo'}:
            assert all(set(c)<= {'gripL','gripR'} for c in contacts),code
    return '; '.join(issues) or 'ok'

accept=[]
mapping=[]
with (output/'coverage.tsv').open('w') as report:
    print('id','name','male','female',sep='\t',file=report)
    for row in rows:
        key,name=row['id'],row['name']
        if row['equipment'] in {'沿用原目录','同义合并'}:continue
        status=[]
        for sex in ('male','female'):
            code=key+'-'+sex
            reason=assess(code)
            if reason=='ok':accept.append(code)
            status.append(reason)
        print(key,name,*status,sep='\t',file=report)
        if 'ok' in status:
            mapping.append(f"  '{name}': ('{key}', {str(status[0]=='ok').lower()}, {str(status[1]=='ok').lower()}),")
(output/'accepted.txt').write_text('\n'.join(accept)+'\n')
(output/'expanded_motion.dart').write_text("""// Generated by tools/catalog/select_clips.py. ID, male available, female available.
const expandedMotion = <String, (String, bool, bool)>{
"""+'\n'.join(mapping)+'\n};\n')
print('probed',len(render),'available',len(accept),'exercises',len(mapping))
