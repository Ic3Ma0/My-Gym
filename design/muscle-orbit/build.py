from pathlib import Path
from collections import Counter
import numpy as np
v=[]; faces=[]; group=''
for line in Path('base.obj').read_text().splitlines():
    if line.startswith('v '): v.append(list(map(float,line.split()[1:])))
    if line.startswith('g '): group=line.split()[1]
    if line.startswith('f ') and group=='body': faces.append([int(x.split('/')[0])-1 for x in line.split()[1:]])
v=np.array(v)
for name,weight in [('caucasian-male-young',1),('universal-male-young-maxmuscle-averageweight',1.0)]:
    for i,x,y,z in np.loadtxt(name+'.target'): v[int(i)]+=weight*np.array([x,y,z])
v=v[:max(map(max,faces))+1]
v[:,1]-=v[:,1].min()
v/=v[:,1].max()
import bpy,base64,math
# Relax upper arms, straighten elbows and narrow stance.
def smooth(a,b,t):
    u=np.clip((t-a)/(b-a),0,1)
    return u*u*(3-2*u)
rest_x=np.abs(v[:,0]).copy()
for p in v:
    X,y,z=p; x=abs(X); sign=np.sign(X)
    w=smooth(.089,.151,x)*smooth(.48,.525,y)*smooth(.858,.79,y)
    if w:
        a=.82*smooth(.19,.249,x)
        dy,dz=y-.697,z-.014
        y1=.697+dy*math.cos(a)-dz*math.sin(a)
        z1=.014+dy*math.sin(a)+dz*math.cos(a)
        a=.46
        dx,dy=x-.114,y1-.786
        p[:]=(1-w)*p+w*np.array([sign*(.114+dx*math.cos(a)+dy*math.sin(a)),.786-dx*math.sin(a)+dy*math.cos(a),z1])
    if y<.48: p[0]-=sign*.031*smooth(.47,.04,y)
    # Smooth fitted shirt and tights; taper neck into the mannequin.
    if .72<y<.79 and x<.093 and z>.068:
        p[2]=min(z,.083-2.1*(x-.045)**2)
    if .845<y<.88:
        p[0]*=1-.24*smooth(.845,.862,y)
        p[2]=.026+(z-.026)*(1-.24*smooth(.845,.862,y))
    if .44<y<.585 and x<.11:
        p[2]=min(z,.068-1.3*x*x)
# Calibrate against the front silhouette in fractions of total height.
def bell(t, center, width):
    return np.exp(-((t-center)/width)**2)

x,y,z=v.T.copy()
side=np.sign(x)
x=np.abs(x)
arm=smooth(.10,.137,rest_x)*smooth(.37,.405,y)
torso=1-arm
# Lower the shoulder girdle and relax the hands outwards.
v[:,1]-=.014*bell(y,.837,.080)*smooth(.02,.065,x)
v[:,1]+=.014*arm*smooth(.62,.46,y)
v[:,0]+=side*arm*(-.011*bell(y,.69,.101)+.008*bell(y,.48,.075)
                  +(x-.156)*.39*bell(y,.6,.058))
v[:,0]+=side*torso*(.006*bell(y,.682,.036)-.004*bell(y,.574,.063)
                    -.007*bell(y,.321,.132))*smooth(.0,.045,x)
# Fill the outer hip and inner calf, relaxing the grip toward the thighs.
v[:,0]+=side*torso*(.005*bell(y,.494,.06)*smooth(.06,.096,x)
                   -.008*bell(y,.238,.092)*(1-smooth(.04,.105,x)))
v[:,0]+=side*arm*.009*smooth(.524,.449,y)*(1-smooth(.122,.150,x))
v[:,1]-=arm*.012*smooth(.524,.449,y)*(1-smooth(.122,.150,x))
# Subtle anatomical relief under the compression fabric.
front=smooth(.026,.06,z)
back=smooth(.012,-.024,z)
pec=bell(x,.048,.042)*bell(y,.746,.034)
sternum=bell(x,0,.009)*bell(y,.744,.048)
abs_line=bell(x,.023,.018)*sum(bell(y,h,.017) for h in (.692,.657,.622))
quad=bell(x,.054,.033)*bell(y,.393,.088)
lat=bell(x,.054,.038)*bell(y,.725,.073)
spine=bell(x,0,.011)*bell(y,.714,.114)
v[:,2]+=torso*(front*(.006*pec-.003*sternum+.002*abs_line+.004*quad)
               -back*(.006*lat-.004*spine+.003*bell(x,.07,.031)*bell(y,.221,.043)))
v[:,2]+=arm*(z-.013)*(.16*bell(y,.71,.035)+.09*bell(y,.615,.045))
# Sink the neck boundary just inside the mannequin collar.
for p in v:
    if .835<p[1]<.889:
        w=smooth(.835,.862,p[1])
        a=math.atan2(p[0],p[2]-.021)
        p[0]=(1-w)*p[0]+w*.029*math.sin(a)
        p[2]=(1-w)*p[2]+w*(.021+.033*math.cos(a))
# Replace detailed facial geometry with a smooth mannequin head.
faces=[f for f in faces if min(v[f,1])<.863]
# Carry the actual neck boundary into the head so both share surface normals.
edges=Counter(tuple(sorted(pair)) for f in faces for pair in zip(f,f[1:]+f[:1]))
border={i for edge,n in edges.items() if n==1 and min(v[list(edge),1])>.80 for i in edge}
def angle(i):
    return math.atan2(v[i,0],v[i,2]-.021)
loop=sorted(border,key=angle)
angles=[angle(i) for i in loop]
for i in loop: v[i,1]=.862
rings=[(.871,.031,.039,.024),(.88,.032,.049,.035),(.906,.042,.055,.033),
       (.945,.048,.059,.031),(.968,.046,.052,.03),(.989,.033,.036,.03),
       (1,.014,.015,.03)]
verts=v.tolist()
for y,rx,rz,z in rings:
    row=[]
    for a in angles:
        row.append(len(verts))
        verts.append((rx*math.sin(a),y,z+rz*math.cos(a)))
    for j in range(len(loop)):
        faces.append([loop[j-1],loop[j],row[j],row[j-1]])
    loop=row
faces.append(loop)
# Closed trainers, low ankle and a distinct outsole.
for side in (-1,1):
    for k,(y,rx,front,heel) in enumerate([
        (-.004,.031,.124,-.023),(.003,.035,.131,-.028),
        (.015,.035,.131,-.028),(.026,.033,.118,-.026),
        (.041,.028,.065,-.025),(.055,.024,.045,-.022),
        (.072,.024,.039,-.021),(.076,.023,.038,-.020),(.076,0,.014,.014)]):
        i=len(verts)
        for j in range(32):
            a=j*math.pi/16
            z=heel+(front-heel)*(.5+.5*math.cos(a))
            verts.append((side*(.082+.122*z)+.85*rx*math.sin(a),y*.95,z*.91))
            if k: faces.append([i+j-32,i+(j+1)%32-32,i+(j+1)%32,i+j])
        if not k: faces.append(list(reversed(range(i,i+32))))
faces=[f for f in faces if max(f)>=len(v) or max(v[f,1])>.051]
mesh=bpy.data.meshes.new('Athlete')
mesh.from_pydata(verts,[],faces)
obj=bpy.data.objects.new('Athlete',mesh)
bpy.context.collection.objects.link(obj)
obj.modifiers.new('Surface','SUBSURF').levels=1
ev=obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
m=ev.to_mesh()
m.calc_loop_triangles()
tri=np.array([t.vertices[:] for t in m.loop_triangles])
idx,ix=np.unique(tri.flatten(),return_inverse=True)
assert len(idx)<65536
data=np.array([tuple(m.vertices[int(i)].co)+tuple(m.vertices[int(i)].normal) for i in idx])
# Scale cross sections about the arm axis, not the body's midline.
# Keep both wrists and shoulders fixed while tapering through the elbow.
x,y,z=data[:,:3].T.copy()
radius=np.abs(x)
axis=np.interp(y,[.53,.58,.62,.66,.70,.74,.77],[.171,.160,.151,.138,.127,.122,.120])
depth=np.interp(y,[.53,.58,.62,.66,.70,.74,.77],[.028,.019,.025,.019,.014,.008,.008])
mask=smooth(.094,.100,radius)*smooth(.528,.578,y)*smooth(.769,.735,y)
upper=bell(y,.705,.037)
lower=bell(y,.636,.059)
data[:,0]+=np.sign(x)*(radius-axis)*mask*(.145*upper-.203*lower)
data[:,2]+=(z-depth)*mask*(.060*upper-.152*lower)
# Ease the proximal forearm into the elbow, relax the upper arm in a neutral pose.
x,y,z=data[:,:3].T.copy()
radius=np.abs(x)
arm_span=smooth(.092,.100,radius)*smooth(.576,.608,y)*smooth(.756,.735,y)
proximal=bell(y,.638,.031)
anterior=smooth(-.006,.024,z-depth)
relax=.004*bell(y,.712,.031)-.002*bell(y,.677,.018)
data[:,0]-=np.sign(x)*(radius-axis)*arm_span*.065*proximal
data[:,2]+=arm_span*(-.076*(z-depth)*proximal
                     +anterior*(-relax-.0013*proximal))
# Translate whole forearm sections to soften the S bend without flattening
# the muscle belly or moving either the wrist or elbow.
shaft=smooth(.106,.116,radius)*smooth(.525,.55,y)*smooth(.681,.653,y)
data[:,2]+=shaft*(.0054*bell(y,.578,.031)-.0042*bell(y,.630,.024))
data[:,0]-=shaft*np.sign(x)*.0018*bell(y,.620,.038)
# Smooth the outer thigh from the hip to mid-thigh, excluding the hands.
x,y,z=data[:,:3].T.copy()
radius=np.abs(x)
thigh=smooth(.047,.104,radius)*smooth(.127,.114,radius)*smooth(.362,.402,y)*smooth(.548,.509,y)
# Fit a continuous hip arc to horizontal slices of the original mesh.
levels=np.linspace(.36,.55,96)
edge_a=ix.reshape(-1,3)
edge_b=np.roll(edge_a,1,axis=1)
widths=[]
for level in levels:
    crossed=(y[edge_a]>level)!=(y[edge_b]>level)
    a,b=edge_a[crossed],edge_b[crossed]
    r=radius[a]+(radius[b]-radius[a])*(level-y[a])/(y[b]-y[a])
    widths.append(r[r<.115].max())
profile=.104-1.25*(y-.438)**2
data[:,0]-=np.sign(x)*thigh*(np.interp(y,levels,widths)-profile)
for index,point in zip(idx,data):
    m.vertices[int(index)].co=point[:3]
m.update()
data[:,3:]=[m.vertices[int(index)].normal[:] for index in idx]
# Short-range ambient visibility from a fixed hemisphere of cosine-weighted rays.
from mathutils import Vector
from mathutils.bvhtree import BVHTree
tree=BVHTree.FromPolygons(data[:,:3].tolist(),ix.reshape(-1,3).tolist(),all_triangles=True)
rays=[]
for i in range(40):
    r=math.sqrt((i+.5)/40)
    a=i*2.399963
    rays.append(Vector((r*math.cos(a),r*math.sin(a),math.sqrt(1-r*r))))
def visibility(row):
    n=Vector(row[3:])
    if n.length<.5: return 1
    rot=n.to_track_quat('Z','Y')
    origin=Vector(row[:3])+n*.0003
    occ=0
    for ray in rays:
        distance=tree.ray_cast(origin,rot@ray,.115)[3]
        if distance is not None: occ+=1-distance/.115
    return 1-occ/len(rays)
ao=np.array([visibility(row) for row in data])
a,b,c=ix.reshape(-1,3).T
src=np.concatenate([a,b,c])
dst=np.concatenate([b,c,a])
for _ in range(2):
    ao=.5*(ao+np.bincount(src,ao[dst])/np.maximum(1,np.bincount(src)))
data=np.column_stack([data,ao])
def encode(a): return base64.b64encode(a.tobytes()).decode()
Path('mesh.js').write_text("const vertices='"+encode((data*30000).round().astype('<i2'))+"', indices='"+encode(ix.astype('<u2'))+"';\n")
