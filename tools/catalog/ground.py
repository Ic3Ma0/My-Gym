"""Place the actual dominant foot surface rather than a nominal ankle height."""
import numpy as np
from body import unit, rot, two_bone


def clearance(b, matrices, sides, key):
    for k in sides:
        j = 5 if k == 'L' else 13
        sole = b.rig.rest[b.rig.weight.argmax(1) == j]
        for row in matrices:
            def point(i, name):
                return row[i] @ np.r_[b.p[name+k], 1]

            foot = row[j]
            low = (sole @ foot[1,:3]).min() + foot[1,3]
            free = key == 'single-leg-slider-leg-curl'
            if low > .005 and not free:
                continue
            hip, knee, ankle = point(j-2,'hip'), point(j-1,'knee'), point(j,'ankle')
            if key.startswith(('quadruped-', 'cat-camel','nordic-hamstring','glute-kickback')):
                # Keep planted knees and equipment fixed. Unpoint the toes.
                for _ in range(3):
                    surface = (sole- b.p['ankle'+k]) @ foot[:,:3].T
                    tip = surface[surface[:,1].argmin()]
                    if abs(tip[2]) < .08:
                        break
                    angle = np.degrees((tip[1]+ankle[1])/tip[2])
                    foot[:,:3] = rot([1,0,0],angle) @ foot[:,:3]
                    foot[:,3] = ankle - foot[:,:3] @ b.p['ankle'+k]
                continue
            # Constant offset for the free leg. Smooth floor transition for
            # moving feet and a small contact margin for the planted soles.
            lift = .042 if free else .5*(np.hypot(low,.002)-low)-.00035
            target = ankle + [0,lift,0]
            pole = knee-hip
            mid, slack = two_bone(hip,target,b.thigh,b.shin,pole)
            assert slack < .001, (key,slack)
            # Minimal rotation around each joint preserves the original twist.
            for n,x,y,u,v in [(j-2,hip,knee,hip,mid),(j-1,knee,ankle,mid,target)]:
                a,c = unit(y-x),unit(v-u)
                axis = np.cross(a,c)
                if np.linalg.norm(axis)>1e-9:
                    r = rot(axis,np.degrees(np.arctan2(np.linalg.norm(axis),a@c)))
                    row[n,:,:3] = r @ row[n,:,:3]
                    row[n,:,3] = u+r@(row[n,:,3]-x)
            foot[:,3] += target-ankle


def kickback(header, raw):
    from body import Body
    from rig import Rig
    data = bytearray(raw)
    offset,size = header['layout']['good']
    rows = np.frombuffer(data,'<f4',size//4,offset).reshape(-1,19,3,4)
    clearance(Body(Rig(header['rig'])),rows,'L','glute-kickback-machine')
    return data
