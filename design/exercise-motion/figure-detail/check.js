// Render-free test of the exact offline preview. Only canvas shadows are stubbed.
const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const formCheck=require('../../../tools/exercise_motion/form-check.js');
const read=path=>vm.runInThisContext(fs.readFileSync(__dirname+'/'+path+'.js','utf8'));
global.window=global;
global.devicePixelRatio=1;
global.document={createElement:()=>({getContext:()=>({createRadialGradient:()=>({addColorStop(){}}),fillRect(){}})})};
read('../../../assets/muscle-orbit/mesh');
for(const file of ['three','motion','legs','grip','rig','equipment','scene'])read('../../../assets/bench-motion/'+file);
read('anatomy');read('studio');
const V=T.Vector3,v=new V(),tmp=new V();
const near=(x,y,eps=1e-6)=>assert(Math.abs(x-y)<eps,x+' vs '+y);
function handles(m,gear){
  const nodes=gear==='db'?m.arms.map(a=>a.grip.children[0]):m.bar.children;
  const rods=nodes.filter(c=>c.geometry.parameters.radiusTop===.009).map(c=>{
    const a=new V().setFromMatrixPosition(c.matrixWorld);
    const axis=new V(0,1,0).transformDirection(c.matrixWorld);
    return {a,axis,half:c.geometry.parameters.height*.5};
  });
  for(const {grip} of m.arms){
    const rod=rods.find(({a,axis,half})=>{
      tmp.subVectors(grip.position,a);
      return Math.abs(tmp.dot(axis))<half&&tmp.cross(axis).length()<1e-6;
    });
    assert(rod,'missed grip');
    near(Math.abs(tmp.set(1,0,0).applyQuaternion(grip.quaternion).dot(rod.axis)),1);
    assert.equal(grip.children.at(-1).children.length,6);
  }
  return rods;
}
// Close the two open rings of a fixed elbow patch with triangle fans.
// Signed tetrahedra measure the enclosed proxy in the posed geometry.
function elbowVolume({geo,rest,pos}){
  const ids=geo.index.array,faces=[],edges=new Map(),count=rest.length;
  const inside=rest.map(v=>v.x>0&&v.arm===1&&v.y>.594&&v.y<.646);
  for(let k=0;k<ids.length;k+=3){
    const a=ids[k],b=ids[k+1],c=ids[k+2];
    if(!inside[a]||!inside[b]||!inside[c])continue;
    faces.push([a,b,c]);
    for(const [i,j] of [[a,b],[b,c],[c,a]])
      if(!edges.delete(j*count+i))edges.set(i*count+j,[i,j]);
  }
  const rims=[[],[]];
  for(const [i,j] of edges.values())rims[+(rest[i].y>.62)].push([j,i]);
  const a=new V(),b=new V(),c=new V(),center=new V(),origin=new V();
  function tetra(i,j,end){
    a.fromArray(pos,3*i).sub(origin);
    b.fromArray(pos,3*j).sub(origin);
    return a.cross(b).dot(end);
  }
  return ()=>{
    origin.fromArray(pos,3*faces[0][0]);
    let total=0;
    for(const [i,j,k] of faces)total+=tetra(i,j,c.fromArray(pos,3*k).sub(origin));
    for(const ring of rims){
      assert(ring.length>4);
      center.set(0,0,0);
      for(const [i] of ring)center.add(c.fromArray(pos,3*i));
      center.divideScalar(ring.length).sub(origin);
      for(const [i,j] of ring)total+=tetra(i,j,center);
    }
    return Math.abs(total)/6;
  };
}
const profile=require('./contour.js');
function checkDent({dent},t){
  // The forearm compresses the inner crease late in the curl.
  assert(Number.isFinite(dent)&&dent<(t<.55?.001:.0027),'biceps double peak: '+dent);
}
function replayCurl(studio){
  const base='6a1b771af25a6dcf5eedcd9bfc95fe2d69550401:design/exercise-motion/figure-detail/';
  const source=['anatomy.js','studio.js'].map(file=>
    require('node:child_process').execFileSync('git',['show',base+file],
      {cwd:__dirname,encoding:'utf8'})).join('\n');
  const historical=vm.runInThisContext('(()=>{'+source+'\nreturn studioModel})()')('curl','ez');
  const measure=profile(historical.skin,historical.model.arms[1]);
  for(const t of [0,.5-.5*Math.cos(.115*2*Math.PI),.5,1]){
    historical.pose(t,true,true,true);
    studio.pose(t,true,true,true,true);
    assert.deepEqual(studio.skin.pos,historical.skin.pos,'修前 geometry drift');
    const old=measure();
    assert.throws(()=>checkDent(old,t),/biceps double peak/);
    console.log('6a1b771 rejected',t,old.dent);
  }
}
function check(name,family,gear){
  const studio=studioModel(family,gear),m=studio.model,{pos,rest,geo}=studio.skin;
  const measure=family==='curl'?profile(studio.skin,m.arms[1]):null;
  if(measure)replayCurl(studio);
  let extended;
  const volume=elbowVolume(studio.skin);
  // Use the same topology and exactly the same rim for the old version.
  const plain=new Float32Array(pos.length),pairs=studio.skin.pairs;
  const baseline=elbowVolume({geo,rest,pos:plain});
  const checkForm=formCheck({...m,pos,rig:rest},name,family,gear);
  const first=new Float32Array(pos.length),previous=new Float32Array(pos.length);
  const stats={};
  function sample(key,value){
    const r=stats[key]??=[Infinity,-Infinity];
    r[0]=Math.min(r[0],value);r[1]=Math.max(r[1],value);
  }
  const lastStep=new Float32Array(pos.length);
  const press=family==='press';
  for(let j=0;j<=64;j++){
    const t=.5-.5*Math.cos(j*Math.PI/32);
    studio.pose(t,true,true,true);
    checkForm(j);
    if(measure){
      const shape=measure();
      checkDent(shape,t);
      sample('dent',shape.dent);
      sample('peak',shape.peak);
      if(!j)extended=shape.peak;
      if(j===32)assert(shape.peak-extended>.008,'missing biceps contraction');
    }
    plain.set(m.pos);
    for(let n=0,k=m.pos.length;n<pairs.length;n+=2)
      for(let d=0;d<3;d++)plain[k++]=.5*(m.pos[3*pairs[n]+d]+m.pos[3*pairs[n+1]+d]);
    const current=volume();
    sample('volume',current);
    sample('relativeVolume',current/baseline());
    if(j%4===0){
      // Inspect actual indexed geometry including the plate rims, never
      // ground-shadow planes. Portrait and landscape use the same short edge.
      for(const [yaw,pitch] of [[0,.03],[1.57,.03],[2.36,.6],[3.14,.25],[.6,1.34]]){
        studio.frame(0,yaw,pitch,1,1);
        const view=studio.camera.projectionMatrix.clone().multiply(studio.camera.matrixWorldInverse);
        let extent=0;
        studio.scene.traverse(o=>{
          if(!o.isMesh||o.geometry.type==='PlaneGeometry')return;
          const attr=o.geometry.attributes.position,mat=view.clone().multiply(o.matrixWorld);
          for(let i=0;i<attr.count;i++){
            v.fromBufferAttribute(attr,i).applyMatrix4(mat);
            extent=Math.max(extent,Math.abs(v.x),Math.abs(v.y));
          }
        });
        sample('frame',extent);
      }
    }
    const rods=handles(m,gear);
    for(const {detail} of studio.fingers){
      const a=detail.attributes.position;
      let min=1;
      for(let k=0;k<a.count;k++)min=Math.min(min,Math.hypot(a.getY(k),a.getZ(k)));
      assert(min>.0089&&min<.011,'finger contact');
    }
    for(const arm of m.arms){
      near(arm.shoulder.distanceTo(arm.elbow),maleFit.upper);
      near(arm.grip.position.distanceTo(arm.elbow),maleFit.fore);
    }
    const plates=press?m.arms.map(a=>a.grip.matrixWorld.clone().invert()):[];
    let seat=1,floor=1,gap=1,step=0,seam=0,shape=0;
    let accel=0;
    for(let k=0;k<pos.length;k++){
      const value=pos[k]-previous[k];
      if(j>1)accel=Math.max(accel,Math.abs(value-lastStep[k]));
      lastStep[k]=value;
    }
    sample('accel',accel);
    for(let i=0;i<rest.length;i++){
      const p=rest[i],k=3*i;
      if(p.cut)continue;
      v.fromArray(pos,k);
      if(!Number.isFinite(v.x+v.y+v.z))throw Error('nonfinite mesh');
      if(!j)v.toArray(first,k);
      if(j===64)seam=Math.max(seam,v.distanceTo(tmp.fromArray(first,k)));
      if(j)step=Math.max(step,v.distanceTo(tmp.fromArray(previous,k)));
      if(p.y<.01){
        floor=Math.min(floor,v.y);
        near(v.distanceTo(tmp.fromArray(first,k)),0);
      }
      if(i<m.rig.length){
        const zone=family==='curl'?p.arm===1&&p.y>.65&&p.y<.73&&p.z>.035:
          p.arm<.1&&p.y>.65&&p.y<.78&&(press?p.z>.05:p.z<-.025);
        if(zone)shape=Math.max(shape,v.distanceTo(tmp.fromArray(m.pos,k)));
      }
      if(p.arm>.1)continue;
      if(press){
        if(Math.abs(v.x)<.073&&v.z<-.06&&v.z>-.34)seat=Math.min(seat,v.y);
        tmp.copy(v).applyMatrix4(plates[+(v.x>0)]);
        gap=Math.min(gap,Math.max(Math.abs(Math.abs(tmp.x)-.065)-.024,Math.hypot(tmp.y,tmp.z)-.056));
      }
      for(const {a,axis,half} of rods){
        tmp.subVectors(v,a);
        tmp.addScaledVector(axis,-Math.max(-half,Math.min(half,tmp.dot(axis))));
        gap=Math.min(gap,tmp.length()-.009);
      }
    }
    sample('floor',floor);sample('gap',gap);sample('step',step);sample('shape',shape);
    if(press)sample('bench',seat-.215);
    previous.set(pos);
    near(seam,0);
  }
  near(stats.floor[0],0);
  near(stats.floor[1],0);
  if(press)for(const value of stats.bench)near(value,0,.0002);
  assert(stats.volume[0]/stats.volume[1]>(press?.67:family==='curl'?.61:.56),'elbow volume');
  assert(stats.relativeVolume[0]>1,'elbow thinning vs original');
  assert(stats.frame[1]<.98,'framing');
  assert(stats.gap[0]>(press?.03:.002),'implement collision');
  assert(stats.step[1]<.022&&stats.accel[1]<.005,'skin jitter');
  assert(stats.shape[1]-stats.shape[0]>(press?.002:.004),'static sculpt');
  console.log(name,geo.index.count/3,JSON.stringify(stats));
}
check('曲杆弯举','curl','ez');
check('平板哑铃卧推','press','db');
check('杠铃俯身划船','row','bar');
