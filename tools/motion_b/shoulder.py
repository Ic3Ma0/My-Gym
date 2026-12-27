"""Offline fit for the pinned selectorized shoulder press, in metres."""
import json
import numpy as np


def fit_handles(header, raw):
    from body import Body, around, rot, unit
    from rig import Rig

    body = Body(Rig(header['rig']))
    p = body.p
    # Male fingers close behind the generic grip pivot. Solve for the
    # centre of the opening and convert back to the mesh pivot below.
    offset = np.array([0., -.007, -.009]) if body.sex == 'male' else np.zeros(3)
    for side in 'LR':
        body.grip[side] += p['gripR'+side] @ offset
    data = bytearray(raw)

    def array(key, shape):
        start, size = header['layout'][key]
        return np.frombuffer(data, '<f4', size//4, start).reshape(shape)

    assert header['rigid'][1] == 'gym-shoulder-press-2'
    frames = array('good', (52, 19, 3, 4))
    arms = array('goodRigid', (52, 3, 7))[:, 1]
    for m, (tx, ty, tz, x, y, z, w) in zip(frames, arms):
        assert y == z == 0
        rotation = np.array([[1, 0, 0], [0, 1-2*x*x, -2*x*w], [0, 2*x*w, 1-2*x*x]])

        def point(i, joint):
            return m[i] @ np.r_[p[joint], 1]

        pose = dict(hips=point(0, 'hips'), pelvis=m[0, :, :3], chest=m[1, :, :3],
                    feet={}, shoulders={}, hands={})
        for j, side, sign in [(6, 'L', -1), (14, 'R', 1)]:
            pose['feet'][side] = (point(j-1, 'ankle'+side), m[j-1, :, :3], np.array([0., 0., 1.]))
            shoulder = point(j, 'shoulder'+side)
            pose['shoulders'][side] = pose['chest'].T @ (shoulder - point(1, 'shoulder'+side))
            # Centres of the two end rings of each straight rubber sleeve.
            # The thumb points towards the bend for a neutral grip.
            bend = np.array([.1695 + sign*.2955, 1.056, .500])
            tip = np.array([.1695 + sign*.285, 1.005, .617])
            goal = rotation @ ((bend+tip)/2) + [tx, ty, tz]
            pole = point(j+1, 'elbow'+side) - shoulder
            if body.sex == 'female':
                pole = rot(unit(goal-shoulder), -10*sign) @ pole
            pose['hands'][side] = goal, around(side, rotation @ (bend-tip), body), pole
        solved, joints = body.solve(pose)
        for j, side in [(6, 'L'), (14, 'R')]:
            assert np.linalg.norm(joints['grip'+side]-pose['hands'][side][0]) < .0001
            solved[j+4, :, 3] -= solved[j+4, :, :3] @ offset
            m[j:j+5] = solved[j:j+5]
    assert np.isfinite(frames).all()
    return data


def close_wrists(files, dep):
    """Stitch the two open wrist rings on each side without moving any vertices."""
    from rig import Rig

    rig = Rig('body-overhead-female')
    meta = json.loads(files[dep+'.json'])
    raw = files[dep+'.bin']
    edges = rig.tri[:, [0, 1, 1, 2, 2, 0]].reshape(-1, 2)
    _, ix, counts = np.unique(np.sort(edges, axis=1), axis=0, return_index=True, return_counts=True)
    boundary = edges[ix[counts == 1]]
    seam = []
    for side in 'LR':
        wrist = rig.at['wrist'+side]
        near = np.linalg.norm(rig.rest - wrist, axis=1) < .05
        path = {i: j for i, j in boundary if near[i] and near[j]}
        rings = []
        while path:
            ring = [next(iter(path))]
            while (n := path.pop(ring[-1])) != ring[0]:
                ring.append(n)
            rings.append(ring)
        assert sorted(map(len, rings)) == [30, 31]
        a, b = rings
        b.reverse()
        xyz = rig.rest
        i, j = np.unravel_index(np.argmin(np.linalg.norm(xyz[a, None]-xyz[b], axis=2)), (len(a), len(b)))
        a = a[i:] + a[:i+1]
        b = b[j:] + b[:j+1]
        # Minimum total squared edge length between unequal closed rings.
        dist = np.sum((xyz[a, None]-xyz[b])**2, axis=2)
        for i, j in np.ndindex(dist.shape):
            if i or j:
                dist[i, j] += min(dist[i-1, j] if i else np.inf, dist[i, j-1] if j else np.inf)
        i, j = len(a)-1, len(b)-1
        while i or j:
            if not j or (i and dist[i-1, j] < dist[i, j-1]):
                seam.append((a[i], a[i-1], b[j]))
                i -= 1
            else:
                seam.append((b[j-1], b[j], a[i]))
                j -= 1
    assert len(seam) == 122
    # Separate UVs prevent interpolation across unrelated texture islands.
    parts = {k: raw[o:o+n] for k, (o,n) in meta['layout'].items()}
    vertices, indices = np.unique(seam, return_inverse=True)
    uv = np.frombuffer(parts['uv'], '<u2').reshape(-1, 2)
    parts['weld'] += vertices.astype('<u2').tobytes()
    parts['uv'] += uv[np.where(rig.weld == vertices[0])[0][0]].tobytes()*len(vertices)
    parts['indices'] += (len(uv)+indices).astype('<u2').tobytes()
    meta['counts'][0] += indices.size
    blob = bytearray()
    for key, part in parts.items():
        meta['layout'][key] = [len(blob), len(part)]
        blob.extend(part)
        blob.extend(bytes(-len(blob)%4))
    files[dep+'.bin'] = bytes(blob)
    files[dep+'.json'] = json.dumps(meta).encode()
