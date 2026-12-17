// Run in Node against the production solver and mesh. Only WebGL is stubbed.
const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const root=__dirname+'/../../';
require('node:child_process').execFileSync('python3',[__dirname+'/catalog.py','--check'],{stdio:'inherit'});
global.window=global;
global.devicePixelRatio=1;
global.document={createElement:()=>({getContext:()=>({createRadialGradient:()=>({addColorStop(){}}),fillRect(){}})})};
for(const path of ['assets/muscle-orbit/mesh','design/exercise-motion/rows',
    ...['three','motion','legs','grip','equipment','rig','scene'].map(f=>'assets/bench-motion/'+f)])
  vm.runInThisContext(fs.readFileSync(root+path+'.js','utf8'));
T.WebGLRenderer=class {setPixelRatio(){} dispose(){} forceContextLoss(){}};
const near=(a,b,e=1e-6)=>assert(Math.abs(a-b)<e,a+' != '+b);
const p=new T.Vector3();
const filters=process.argv.slice(2);
for(const key of filters)if(!rows.some(([n,f])=>n===key||f===key)){
  console.error('Unknown motion or family:',key);
  process.exit(1);
}
const formCheck=require('./form-check.js');

let sample;
for(const [name,family,gear,degrees] of rows){
  if(filters.length&&!filters.includes(name)&&!filters.includes(family))continue;
  try {
  const model=createPress({},vertices,indices,family,gear);
  model.theme(false);
  const form=formCheck(model,name,family,gear);
  let gap=1,plate=1,range=0,last,foot,first,rope;
  const {arms,rig,pos}=model;
  for(let j=0;j<=64;j++){
    sample=j;
    const t=.5-.5*Math.cos(j*Math.PI/32);
    const cable=model.pose(degrees||0,t);
    form(j);
    if(cable){
      rope??=cable.front+cable.rear;
      near(rope,cable.front+cable.rear);
      near(cable.stack,.217+t*pullFit.travel);
      near(arms[0].grip.position.z,pullFit.line);
    }
    const h=arms[0].grip.position;
    if(family==='squat'&&gear==='bar')near(h.z,.008+.019*t);
    first??=h.clone();
    if(j===64)near(first.distanceTo(h),0);
    if(last)assert(last.distanceTo(h)<.035);
    last=h.clone();
    near(h.x,-arms[1].grip.position.x);
    for(const b of arms){
      near(b.shoulder.distanceTo(b.elbow),maleFit.upper);
      near(b.elbow.distanceTo(b.grip.position),maleFit.fore);
      near(h.y,b.grip.position.y);
      near(h.z,b.grip.position.z);
      if(gear==='bar'||gear==='cable')near(b.grip.quaternion.z,0);
    }
    // Inspect actual EZ handle meshes in world space, not just controller data.
    const segments=[];
    if(gear==='ez'){
      model.bar.updateMatrixWorld(true);
      for(const rod of model.bar.children){
        if(rod.geometry.parameters.radiusTop!==.009)continue;
        const half=rod.geometry.parameters.height/2;
        const a=new T.Vector3(0,-half,0).applyMatrix4(rod.matrixWorld);
        const b=new T.Vector3(0,half,0).applyMatrix4(rod.matrixWorld);
        segments.push([a,b.sub(a)]);
      }
      for(const {grip} of arms){
        const handle=segments.find(([a,d])=>a.clone().addScaledVector(d,.5).distanceTo(grip.position)<1e-6);
        assert(handle,'palm off handle');
        const axis=new T.Vector3(1,0,0).applyQuaternion(grip.quaternion);
        near(Math.abs(axis.dot(handle[1].clone().normalize())),1);
      }
    }
    if(gear==='bar'||gear==='cable'){
      const shaft=model.bar.children[0];
      model.bar.updateMatrixWorld(true);
      const axis=new T.Vector3(0,1,0).transformDirection(shaft.matrixWorld);
      const center=new T.Vector3().setFromMatrixPosition(shaft.matrixWorld);
      for(const {grip} of arms){
        const d=grip.position.clone().sub(center);
        near(d.clone().cross(axis).length(),0);
        assert(d.length()<shaft.geometry.parameters.height/2);
        near(Math.abs(axis.dot(new T.Vector3(1,0,0).applyQuaternion(grip.quaternion))),1);
      }
    }
    if(j%4 && family!=='rdl' && family!=='row')continue;
    let frameGap=1;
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
    let floor=1,cuff=0,seat=1,pad=1;
    const delta=new T.Vector3();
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
      if(family==='raise' && v.arm===1 && Math.abs(v.y-.53)<.003 && v.x>0){
        const b=arms[1];
        const axis=b.grip.position.clone().sub(b.elbow).normalize();
        delta.subVectors(p,b.elbow);
        cuff=Math.max(cuff,delta.cross(axis).length());
      }
      if(v.arm>.1)continue;
      if(cable){
        if(Math.abs(p.x)<.082 && p.z>-.19 && p.z<-.01 && v.y<.57)seat=Math.min(seat,p.y);
        if(v.y<.48 && v.y>.21)pad=Math.min(pad,Math.hypot(p.z-.004,p.y-pullFit.pad));
      }
      const radius=Math.hypot(p.y-h.y,p.z-h.z);
      if(gear==='bar'||gear==='cable')frameGap=Math.min(frameGap,radius-.009);
      for(const [a,d] of segments){
        delta.subVectors(p,a);
        delta.addScaledVector(d,-Math.max(0,Math.min(1,delta.dot(d)/d.lengthSq())));
        gap=Math.min(gap,delta.length()-.009);
      }
      if(gear==='db'){
        // Compare the actual side to its bell (neutral grips are mirrored).
        const hand=arms[+(p.x>0)].grip;
        p.sub(hand.position).applyQuaternion(hand.quaternion.clone().invert());
        const scale=family==='press'?1:.79;
        const dx=Math.abs(Math.abs(p.x)-.065*scale)-.024*scale;
        plate=Math.min(plate,Math.max(dx,Math.hypot(p.y,p.z)-.056*scale));
      }
    }
    if(cable){
      near(seat,pullFit.seat+.0225,.002);
      near(pad,.034,.002);
    }
    if(family==='raise')assert(cuff>.011 && cuff<.026,'wrist radius '+cuff);
    gap=Math.min(gap,frameGap);
    if(family==='rdl'||family==='row'){

      assert(frameGap>.001 && (family==='row'&&j!==32 || frameGap<.016),'shaft clearance '+frameGap);
      assert(h.y>.112,'plate hits floor');
    }
    range=Math.max(range,Math.abs(floor));
  }
  near(range,0);
  assert(gap>=0 && plate>=0, name+" intersects torso or legs "+Math.min(gap,plate));
  if(gear==='bar'&&family==='squat')assert(gap>.0008 && gap<.003);
  console.log(name,'OK',Math.min(plate,gap)<1?Math.min(plate,gap).toFixed(5):'');
  if(degrees!==null){
    for(let angle=0;angle<=45;angle+=5){
      for(const t of [0,.25,.5,.75,1]){
        model.pose(angle,t);
        if(gear==='bar'){
          for(const b of arms){
            near(Math.abs(b.grip.position.x),.25);
            near(b.elbow.distanceTo(b.grip.position),maleFit.fore);
          }
        }
        assert(arms[1].grip.position.x>.095);
        for(const [i,v] of foot)near(v.distanceTo(p.fromArray(pos,3*i)),0);
      }
    }
  }
  model.dispose();
  }catch(error){
    console.error(name,'frame',sample,error.message.split('\n').filter(Boolean).at(-1));
    process.exitCode=1;
  }
}
