import json
import numpy as np


def shape_thumbs(files, dep):
    """Round the collapsed thumb surfaces in the pinned male grip mesh."""
    from rig import Rig

    rig = Rig('body-overhead-male')
    raw = bytearray(files[dep+'.bin'])
    start, size = rig.header['layout']['bind']
    bind = np.frombuffer(raw, '<f4', size//4, start).reshape(-1, 4)
    for bone, sign in [(10, -1), (18, 1)]:
        # Grow only along the thumb surface, stopping at the thenar crease.
        rows = np.flatnonzero((rig.bones == bone) & (rig.bind[:, 3] > .99999))
        owner = rig.owner[rows]
        xyz = rig.bind[rows, :3] * [sign*1000, 1000, 1000]
        patch = np.zeros(len(rig.spans), bool)
        patch[owner[xyz[:, 2].argmax()]] = True
        for _ in range(15):
            patch[rig.tri[patch[rig.tri].any(axis=1)]] = True
        rim = rig.tri[patch[rig.tri].any(axis=1)].ravel()
        extra = owner[(xyz[:,0] < -22) & (xyz[:,2] > 10)]
        patch[np.intersect1d(rim,extra)] = True
        faces = rig.tri[patch[rig.tri].any(axis=1)]
        vertices, tri = np.unique(faces, return_inverse=True)
        tri = tri.reshape(-1, 3)
        side = "L" if sign < 0 else "R"
        idx = np.searchsorted(owner, vertices)
        p = (rig.rest[vertices]-rig.at["grip"+side]) @ rig.at["gripR"+side] * [sign*1000,1000,1000]
        moving = patch[vertices] & np.isin(vertices, owner)
        x, y, z = p.T.copy()
        d = .8*y+.6*(z-30)
        # Centreline of the folded digit, from web to tip (mm).
        knots = [-28,-16,-6,4,14,24,36]
        path = [[-28,-19,17],[-31,-21,31],[-36,-21,37],[-46,-10,39],
                [-55,3,30],[-57,13,15],[-55,20,-1]]
        center = np.column_stack([np.interp(d, knots, a) for a in zip(*path)])
        weight = np.clip((d+23)/19,0,1)*moving
        p += weight[:,None]*(center-np.column_stack([
            np.interp(d,knots,[-28,-28,-29,-31,-34,-36,-39]), .8*d-.6*7, 30+.6*d+.8*7]))
        edges = np.vstack([tri[:,[0,1]],tri[:,[1,2]],tri[:,[2,0]]])
        a,b = edges.T
        degree = np.bincount(a)[:,None]
        for _ in range(65):
            # Surface pressure and Laplacian relaxation with a fixed perimeter.
            u,v,w = p[tri].transpose(1,0,2)
            n = np.cross(v-u,w-u)*sign
            normal = np.zeros_like(p)
            np.add.at(normal,tri.ravel(),n.repeat(3,axis=0))
            normal /= np.maximum(np.linalg.norm(normal,axis=1,keepdims=True),1e-9)
            mean = np.zeros_like(p)
            np.add.at(mean,a,p[b])
            delta = .26*(mean/degree-p)+.14*normal
            p[moving] += delta[moving]
        # Separate the web from the index and curl the distal pad toward it.
        p[:,1] -= 8*np.exp(-np.sum(((p-[-31,-4,19])/[13,11,12])**2,axis=1))
        p[:,0] += 3.3*np.clip((d-12)/12,0,1)
        bind[rows[idx[moving]],:3] = p[moving]*[sign*.001,.001,.001]
    # The pinned right thumb has a four-edge opening across UV islands.
    # Oppose its boundary winding and use a local UV sample for the cap.
    meta = rig.header
    parts = {k: bytes(raw[o:o+n]) for k, (o, n) in meta['layout'].items()}
    rim = [21204, 21251, 21311, 21252]
    edges = rig.tri[:, [0, 1, 1, 2, 2, 0]].reshape(-1, 2)
    assert set(map(tuple, edges[np.isin(edges, rim).all(axis=1)])) == set(zip(rim[1:]+rim[:1], rim))
    parts['weld'] += np.array(rim, dtype='<u2').tobytes()
    uv = np.frombuffer(parts['uv'], '<u2').reshape(-1, 2)
    parts['uv'] += uv[np.flatnonzero(rig.weld == 21311)[0]].tobytes()*4
    parts['indices'] += (len(uv)+np.array([0,1,2,0,2,3])).astype('<u2').tobytes()
    meta['counts'][0] += 6
    blob = bytearray()
    for key, part in parts.items():
        meta['layout'][key] = [len(blob), len(part)]
        blob.extend(part)
        blob.extend(bytes(-len(blob)%4))
    files[dep+'.bin'] = bytes(blob)
    files[dep+'.json'] = json.dumps(meta).encode()
