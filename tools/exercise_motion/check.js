// Run in Node against the production solver and mesh. Only WebGL is stubbed.
const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const root=__dirname+'/../../';
global.window=global;
global.devicePixelRatio=1;
global.document={createElement:()=>({getContext:()=>({createRadialGradient:()=>({addColorStop(){}}),fillRect(){}})})};
for(const path of ['assets/muscle-orbit/mesh','design/exercise-motion/rows',
    ...['three','motion','legs','grip','equipment','rig','scene'].map(f=>'assets/bench-motion/'+f)])
  vm.runInThisContext(fs.readFileSync(root+path+'.js','utf8'));
T.WebGLRenderer=class {setPixelRatio(){} dispose(){} forceContextLoss(){}};
const near=(a,b,e=1e-6)=>assert(Math.abs(a-b)<e,a+' != '+b);
const p=new T.Vector3();
for(const [name,family,gear,degrees] of rows){
  const model=createPress({},vertices,indices,family,gear);
  model.theme(false);
  let gap=1,plate=1,range=0,last,foot,first,rope;
  const {arms,rig,pos}=model;
  for(let j=0;j<=64;j++){
    const t=.5-.5*Math.cos(j*Math.PI/32);
    const cable=model.pose(degrees||0,t);
    if(cable){
      rope??=cable.front+cable.rear;
      near(rope,cable.front+cable.rear);
      near(cable.stack,.217+t*.245);
    }
    const h=arms[0].grip.position;
    if(family==='squat'&&gear==='bar')near(h.z,.008+.019*t);
    first??=h.clone();
    if(j===64)near(first.distanceTo(h),0);
    if(last)assert(last.distanceTo(h)<.035);
    last=h.clone();
    near(h.x,-arms[1].grip.position.x);
    for(const b of arms){
      near(b.shoulder.distanceTo(b.elbow),.162);
      near(b.elbow.distanceTo(b.grip.position),.143);
      near(h.y,b.grip.position.y);
      near(h.z,b.grip.position.z);
      if(gear==='bar'||gear==='cable')near(b.grip.quaternion.z,0);
    }
    if(j%4)continue;
    if(gear!=='free'){
      for(const arm of arms){
        const palm=arm.grip.children.at(-1);
        for(const finger of palm.children){
          const vs=finger.geometry.attributes.position.array;
          let closest=1;
          for(let k=0;k<vs.length;k+=3)closest=Math.min(closest,Math.hypot(vs[k+1],vs[k+2]));
          assert(closest>.0089&&closest<.011);
        }
      }
    }
    let floor=1;
    for(let i=0;i<rig.length;i++){
      const v=rig[i];
      if(v.cut)continue;
      p.fromArray(pos,3*i);
      assert(Number.isFinite(p.x+p.y+p.z));
      if(v.y<.01){
        floor=Math.min(floor,p.y);
        foot??=new Map();
        if(!foot.has(i))foot.set(i,p.clone());
        near(foot.get(i).distanceTo(p),0);
      }
      if(v.arm>.1)continue;
      const radius=Math.hypot(p.y-h.y,p.z-h.z);
      if(gear==='bar'||gear==='cable')gap=Math.min(gap,radius-.009);
      if(gear==='db'){
        p.x=-Math.abs(p.x);
        p.sub(h).applyQuaternion(arms[0].grip.quaternion.clone().invert());
        const scale=family==='curl'?.79:1;
        const dx=Math.abs(Math.abs(p.x)-.065*scale)-.024*scale;
        plate=Math.min(plate,Math.max(dx,Math.hypot(p.y,p.z)-.056*scale));
      }
    }
    range=Math.max(range,Math.abs(floor));
  }
  near(range,0);
  assert(gap>=0 && plate>=0, name+' intersects torso or legs');
  if(gear==='bar'&&family==='squat')assert(gap<.003);
  console.log(name,{gap,plate,range});
  if(degrees===0){
    for(let angle=0;angle<=45;angle+=5){
      for(const t of [0,.25,.5,.75,1]){
        model.pose(angle,t);
        assert(arms[1].grip.position.x>.095);
        for(const [i,v] of foot)near(v.distanceTo(p.fromArray(pos,3*i)),0);
      }
    }
  }
  model.dispose();
}
