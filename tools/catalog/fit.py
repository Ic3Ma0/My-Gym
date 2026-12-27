"""Fit selected equipment to the fixed solver output in a separate working copy."""
import json, struct, sys
from pathlib import Path
import numpy as np

src, dest = (Path(p).resolve() for p in sys.argv[1:3])
assert src != dest and (dest/'data/clips').is_dir()
sys.path.insert(0,str(src/'motions'))
from body import Body, around, unit, rot, Z, turn, two_bone
from rig import Rig

RDL = 'smith-machine-sumo-romanian-deadlift'
SMITH = 'smith-machine-seated-overhead-press'
SIDE = 'smith-machine-single-arm-shoulder-press-seated-side-on'
SHRUG = 'standing-calf-raise-machine-shrug'
HACK = 'reverse-hack-squat'
PULL = 'machine-lat-pullover'
HALO = 'dumbbell-halo'

STRAPS=('suspension-standing-triceps-extension','suspension-kneeling-triceps-extension')
MOBILITY=('broomstick-pass-throughs','band-shoulder-dislocates')

def solve(body, m, targets, high=False):
    def point(i, joint):
        return m[i] @ np.r_[body.p[joint], 1]
    pose = dict(hips=point(0,'hips'),pelvis=m[0,:,:3],chest=m[1,:,:3],
                feet={},shoulders={},hands={})
    for j,k in [(6,'L'),(14,'R')]:
        pose['feet'][k] = point(j-1,'ankle'+k),m[j-1,:,:3],np.array([0.,0.,1.])
        shoulder=point(j,'shoulder'+k)
        pose['shoulders'][k]=pose['chest'].T @ (shoulder-point(1,'shoulder'+k))
        target,orientation=targets.get(k,(m[j+4,:,3],m[j+4,:,:3] @ body.p['gripR'+k].T))
        pose['hands'][k]=target,orientation,(np.array([-.25 if k=='L' else .25,.6,.8]) if high else point(j+1,'elbow'+k)-shoulder)
    solved,w=body.solve(pose)
    for k in targets:
        delta=targets[k][0]-w["grip"+k]
        if np.linalg.norm(delta)>.0001:
            assert np.linalg.norm(delta)<.007
            pose["shoulders"][k]+=pose["chest"].T @ delta
    solved,w=body.solve(pose)
    for j,k in [(6,'L'),(14,'R')]:
        if k in targets:
            assert np.linalg.norm(w['grip'+k]-targets[k][0])<.001
            m[j:j+5]=solved[j:j+5]

SLIDERS = {'slider-adductor-slide':'R','single-leg-slider-leg-curl':'R','towel-slide-leg-curl':'LR','body-saw':'LR'}

def support_feet(b, matrices, parts, key):
    # Follow the actual heel/toe surface. Only solve the loaded leg(s).
    own = b.rig.weight.argmax(1)
    for k,disc in zip(SLIDERS[key],parts.transpose(1,0,2,3)):
        j = 3 if k=='L' else 11
        mask = own == j+2
        p = b.p
        for row, pad in zip(matrices,disc):
            def at(n, bone):
                return row[n] @ np.r_[p[bone+k],1]
            hip, knee, ankle = at(j,'hip'), at(j+1,'knee'), at(j+2,'ankle')
            if key=='slider-adductor-slide':
                # Centre the disk beneath the loaded sole, away from its heel edge.
                pad[:,2] += .04
            pole = knee-hip
            reach = np.linalg.norm(ankle-hip)
            for _ in range(2):
                target = ankle.copy()
                target[1] += pad[1,1] - .0007 - b.rig.pose(row)[mask,1].min()
                if key=='body-saw':
                    # Maintain straight legs by moving both sliders with the toes.
                    target[2] = hip[2]-np.sqrt(reach**2-np.sum((target[:2]-hip[:2])**2))
                    pad[:,2] += target[2]-ankle[2]
                mid, slack = two_bone(hip,target,b.thigh,b.shin,pole)
                assert slack < 1e-5
                for n,a,c,x,y in [(j,'hip','knee',hip,mid),(j+1,'knee','ankle',mid,target)]:
                    r = turn(p[c+k]-p[a+k],Z,y-x,np.cross(np.cross(target-hip,pole),y-x))
                    row[n,:,:3] = r
                    row[n,:,3] = x-r@p[a+k]
                row[j+2,:,3] += target-ankle
                ankle = target

from ground import clearance
FLOOR = dict(line.split() for line in Path('tools/catalog/floor.tsv').read_text().splitlines()[1:])
SEAM = {name+'-'+sex for name in (HALO,*MOBILITY,'open-book-rotation','freestyle-swim',
        'backstroke-swim','swim-sprint-intervals') for sex in ('male','female')}
SEAM.update(['single-arm-overhead-cable-extension-female','single-arm-tricep-extension-male'])


def towels(h, data, pads):
    # Folded fabric, with blue woven bands inset at the two outside ends.
    pieces, motion = [], []
    for z,width in [(-.116,.014),(-.092,.006),(.116,.014),(.092,.006)]:
        for pad in pads.transpose(1,0,2,3):
            strip = pad.copy()
            strip[:,:,2] += z
            strip[:,0,1] = .013
            strip[:,1,1] = .0148
            pieces.append([1,.172,width,0x57788E])
            motion.append(strip)
    for pad in pads.transpose(1,0,2,3):
        fold = pad.copy()
        fold[:,1,1] = .007
        pieces.append([1,.186,.292,0x93AEBB])
        motion.append(fold)
    for pad in pads.transpose(1,0,2,3):
        pad[:,0,1] = .006
        pieces.append([1,.176,.278,0xDEE6E9])
        motion.append(pad)
    payload = np.stack(motion,axis=1).astype('<f4').tobytes()
    h['parts'] = pieces + h['parts'][2:]
    h['layout']['goodParts'] = [len(data),len(payload)]
    return data+payload

def fit(key,sex):
    path=Path('data/clips')/(key+'-'+sex+'.bin')
    blob=(src/path).read_bytes()
    start=int.from_bytes(blob[4:8],'little')
    h=json.loads(blob[8:start])
    data=bytearray(blob[start:])
    def array(tag,shape):
        offset,size=h['layout'][tag]
        return np.frombuffer(data,'<f4',size//4,offset).reshape(shape)
    b=Body(Rig(h['rig']))
    m=array('good',(-1,19,3,4))
    a=array('goodParts',(len(m),-1,2,3)) if 'goodParts' in h['layout'] else np.empty(0)
    code = key+'-'+sex
    if code in SEAM:
        h['continuousShoulder']=True
    if code in FLOOR:
        clearance(b,m,FLOOR[code],key)
    if key in (SMITH,SIDE,RDL):
        # Move the whole rack together, including the pulley endpoints.
        # The loaded carriage travels along inclined guides. Solve each arm
        # against the centreline of its actual cylinder, not a vertical path.
        side=key==SIDE
        r=array('goodRigid',(len(m),2,7))
        dz=np.array([0,0,0 if key!=SMITH else .045])
        h['pieces'][-1][1:4]=(np.array(h['pieces'][-1][1:4])+dz).tolist()
        r[:,:,:3]+=dz
        a+=dz
        if side:
            for moving in (r,a):
                moving[:]=moving[:1]+.975*(moving-moving[:1])
        for row,car in zip(m,r[:,0]):
            targets={}
            for j,k in [(10,'L')] if side else [(10,'L'),(18,'R')]:
                target=row[j,:,3].copy()
                target[1]=car[1]+1.075825
                axis=0 if side else 2
                target[axis]=car[axis]+.223753
                targets[k]=target,row[j,:,:3] @ b.p['gripR'+k].T
            solve(b,row,targets)
    if key in (HACK,SHRUG):
        # Fit the underside of the pads to the upper arm surface, excluding
        # neck and head. Connect them to the actual moving carriage.
        shrug=key==SHRUG
        extra=[]
        if not shrug:
            for row in m:
                targets={}
                for sign,k,j in [(-1,'L',6),(1,'R',14)]:
                    sh=row[j] @ np.r_[b.p['shoulder'+k],1]
                    targets[k]=(sh+[sign*.042,.225,.37],around(k,[-sign,0,0],b))
                solve(b,row,targets,True)
        for sign,k,j in [(-1,'L',6),(1,'R',14)]:
            side=int(sign>0)
            pad=a[:,2*side if shrug else 1+side]
            for i,row in enumerate(m):
                sh=row[j] @ np.r_[b.p['shoulder'+k],1]
                x=sign*(.186 if sex=='female' else .209)
                z=sh[2]
                surface=b.rig.pose(row)
                near=surface[(abs(surface[:,0]-x)<.048)&(abs(surface[:,2]-z)<.092)]
                y=near[:,1].max()+.035
                pad[i]=[[x,y,z-.10],[x,y,z+.10]]
            if shrug:
                arm=a[:,2*side+1]
                arm[:,0]=pad[:,1]+[0,.025,-.025]
                arm[:,1,0]=sign*.218
                arm[:,1,2]=h['pieces'][0][3]-.01
                a[:,side+4,1]=arm[:,0]
                extra.append(a[:,side+4,:1]+np.array([[-.06,0,0],[.06,0,0]]))
                h['parts'].append([0,.03,.03,3159355])
            else:
                # Tie shoulder pad to chest pad and mount each handle above the carriage.
                top=a[:,0,1].copy()
                top[:,0]=sign*.11
                grasp=m[:,j+4,:,3]
                mount=pad[:,1]-[sign*.032,0,.005]
                inside=grasp-[sign*.07,0,0]
                extra.extend([np.stack([mount,top],axis=1),np.stack([mount,inside],axis=1),
                              np.stack([inside,grasp+[sign*.07,0,0]],axis=1)])
                h['parts'].extend([[1,.038,.038,12239298],[0,.032,.032,12239298],[0,.03,.03,3159355]])
        if not shrug:
            # The fixed uprights were too narrow for the male forearms.
            name='equipment/'+h['stationary']
            buf=bytearray((src/'data'/(name+'.bin')).read_bytes())
            meta=json.loads((src/'data'/(name+'.json')).read_bytes())
            size=meta['layout']['positions'][1]
            xyz=np.frombuffer(buf,'<f4',size//4).reshape(-1,3)
            rails=abs(xyz[:,0])>.33
            xyz[rails,0]+=np.sign(xyz[rails,0])*.039
            (dest/'data'/(name+'.bin')).write_bytes(buf)
            axle=a[:,4,0].copy()
            axle[:,0]=0
            extra.append(np.stack([axle,a[:,0].mean(1)],axis=1))
            h['parts'].append([1,.05,.05,12239298])
        if shrug:
            height,mount=a[0,1,1,1:]
            h['parts'].append([1,.065,.065,12239298,-.24,float(height),float(mount),.24,float(height),float(mount)])
            # Drop the two old stationary rubber grips, preserving the step.
            name='equipment/'+h['stationary']
            meta=json.loads((src/'data'/(name+'.json')).read_bytes())
            assert meta['counts']==[900,864]
            meta['counts']=meta['counts'][:1]
            meta['colors']=meta['colors'][:1]
            off=meta['layout']['indices'][0]
            meta['layout']['indices'][1]=1800
            (dest/'data'/(name+'.json')).write_text(json.dumps(meta))
            (dest/'data'/(name+'.bin')).write_bytes((src/'data'/(name+'.bin')).read_bytes()[:off+1800])
        payload=np.stack([*a.transpose(1,0,2,3),*extra],axis=1).astype('<f4').tobytes()
        h['layout']['goodParts']=[len(data),len(payload)]
        data=data+payload
    if key==PULL:
        # Cylindrical elbow rollers on the outside of each arm. Extend
        # their axles to the two rotating lever pivots.
        for sign,j in [(-1,0),(1,4)]:
            h['parts'][j+1]=[0,.072,.072,3817544]
            if sex=='male':
                a[:,j+1,:,0]+=sign*.017
            for i,row in enumerate(m):
                surface=b.rig.pose(row)
                yz=a[i,j+1,0,1:]
                near=surface[np.linalg.norm(surface[:,1:]-yz,axis=1)<.035]
                edge=(near[:,0]*sign).max()
                a[i,j+1,0,0]=sign*(edge-.012)
            a[:,j+1,1,0]=sign*.405
    if key in STRAPS:
        # Separate the two anchors along the fixed top crossbar.
        for index,sign in [(3,-1),(7,1)]:
            a[:,index,0,0]=sign*.29
            a[:,index,0,1]+=.053
    if key in MOBILITY:
        for row,parts in zip(m,a):
            center=parts[0].mean(0)
            if center[1]>1.28 or center[2]<0: continue
            dz=.06*np.clip((1.28-center[1])/.38,0,1)
            parts[:,:,2]+=dz
            parts[:,:,1]+=dz*1.35
            targets={}
            for j,k in [(10,'L'),(18,'R')]:
                target=row[j,:,3]+[0,dz*1.35,dz]
                targets[k]=target,row[j,:,:3] @ b.p['gripR'+k].T
            solve(b,row,targets)
    if key=='suspension-body-saw' and sex=='male':
        # Move each loop and both strap endpoints together to meet the sole.
        for j,i in [(5,3),(13,7)]:
            shift = m[:,j,:,1]*.005
            a[:,i-2:i,1] += shift[:,None]
            a[:,i] += shift[:,None]
    if key in SLIDERS:
        support_feet(b,m,a,key)
        if key=='towel-slide-leg-curl':
            data=towels(h,data,a)
    if key=='burpee':
        # Landing after the jump: the unconstrained palm flips through the
        # wrist when the elbows bend. Solve elbow-to-palm as one segment.
        assert len(m)==67
        for i in range(57,66):
            row=m[i]
            targets={}
            for k,j in [('L',6),('R',14)]:
                sh=row[j] @ np.r_[b.p['shoulder'+k],1]
                grip=row[j+4,:,3].copy()
                pole=np.array([-1 if k=='L' else 1,0.,-.15])
                elbow,_=two_bone(sh,grip,b.upper,b.fore+.09,pole)
                axis=unit(grip-elbow)
                gain=min(1,(i-56)/2,(66-i)/2)
                axis=unit(gain*axis+(1-gain)*row[j+4,:,1])
                front=unit(np.cross(row[j+4,:,0],axis))
                q=np.stack([np.cross(axis,front),axis,front],axis=1)
                targets[k]=grip,q @ b.p['gripR'+k].T
            solve(b,row,targets)
    if key==HALO:
        for row,parts in zip(m,a):
            axis=unit(parts[0,1]-parts[0,0])
            center=parts[0].mean(0)
            center+=unit(center-[0,center[1],0])*.033
            # A longer two-hand handle gives each fist its own grip.
            for part,(u,v) in zip(parts,[(-.15,.15),(-.18,-.122),(.122,.18)]):
                part[:]=[center+axis*u,center+axis*v]
            targets = {k:(center+sign*.059*axis,row[j,:,:3] @ b.p['gripR'+k].T)
                       for k,sign,j in [('L',-1,10),('R',1,18)]}
            # Relax the female wrist toward the forearm in small steps, keeping
            # both grip centres fixed. Re-solve the elbow after each correction.
            if sex=='male':
                solve(b,row,targets)
                continue
            for threshold,gain in [(25,.38),(33,.35),(33,.35)]:
                for k,j in [('L',10),('R',18)]:
                    grip,q = targets[k]
                    elbow = row[j-3] @ np.r_[b.p['elbow'+k],1]
                    wrist = row[j-1] @ np.r_[b.p['wrist'+k],1]
                    hand, fore = unit(q @ b.grip[k]), unit(wrist-elbow)
                    bend = np.degrees(np.arccos(np.clip(hand @ fore,-1,1)))
                    if bend > threshold:
                        targets[k] = grip,rot(np.cross(hand,fore),gain*(bend-threshold)) @ q
                solve(b,row,targets)
    assert np.isfinite(m).all() and np.isfinite(a).all()
    head=json.dumps(h,separators=(',',':')).encode()
    offset=((len(head)+23)//16)*16
    (dest/path).write_bytes(b'TTF1'+struct.pack('<I',offset)+head.ljust(offset-8)+data)

codes = {key+'-'+sex for key in ('burpee',SMITH,SIDE,SHRUG,HACK,PULL,HALO,'suspension-body-saw',*SLIDERS,*STRAPS,*MOBILITY)
         for sex in ('male','female')} | {RDL+'-male'} | SEAM | set(FLOOR)
for code in sorted(codes-{'glute-kickback-machine-male'}):
    print(code,flush=True)
    fit(*code.rsplit('-',1))
