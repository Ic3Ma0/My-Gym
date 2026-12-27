// Run with node tools/motion_b/shoulder.cjs [path/to/motion-b].
const { chromium } = require('playwright');
const { pathToFileURL } = require('node:url');
const assert = require('node:assert/strict');

async function measure(sex) {
  startMotion('selectorized-overhead-press-machine',sex,0,false,0xd6bb87);
  while (!ready) {
    if (closed) throw Error('load failed');
    await new Promise(resolve => setTimeout(resolve,20));
  }
  const {skin,body} = player.loaded;
  const {now,places,weld,points} = skin;
  const vector = (...xyz) => player.camera.position.clone().set(...xyz);
  const edges = new Map();
  const indices = body.index.array;
  for (let i=0;i<indices.length;i+=3) {
    for (let j=0;j<3;j++) {
      const a=weld[indices[i+j]], b=weld[indices[i+(j+1)%3]];
      const key = Math.min(a,b)+','+Math.max(a,b);
      edges.set(key,(edges.get(key)??0)+(a<b?1:-1));
    }
  }
  const boundary = [...edges].filter(([,n])=>n).map(([pair])=>Number(pair.split(',')[0]));
  const female = sex==='female';
  const height = female?1.71:1.82;
  const output = [];
  for (const sign of [-1,1]) {
    const j = sign<0?6:14;
    const stats = {sex,side:sign<0?'L':'R',frames:player.frames};
    function peak(k,x) {stats[k]=Math.max(stats[k]??0,x);}
    // The solver projects the outward thumb direction perpendicular to
    // the rest palm. In grip coordinates this differs slightly from +/-X.
    const along = vector(sign*(female ? .43 : .35),-1,.1).normalize();
    const x = along.clone().cross(vector(0,0,1)).normalize();
    const z = x.clone().cross(along);
    const thumb = vector(sign*x.x,0,sign*z.x).normalize();
    // Sample the actual skinned hand in a 70 mm band of the straight
    // sleeve. A single contact triangle cannot establish a wrapped grip.
    const vertices = [];
    let influence = 0;
    skin.spans.forEach((n,v)=>{
      for (let i=0;i<n;i++,influence++) {
        if (skin.bones[influence]===j+4 && skin.bind[4*influence+3]>.9) vertices.push(v);
      }
    });
    let prev;
    for (let f=0;f<=player.frames;f++) {
      player.seek(f%player.frames);
      const matrix = k => player.camera.matrix.clone().set(...now.slice(k*12,k*12+12),0,0,0,1);
      const arm = Array.from({length:5},(_,i)=>matrix(j+i));
      const grip = arm[4];
      const q = player.camera.quaternion.clone().fromArray(places,10).normalize();
      const shift = vector().fromArray(places,7);
      const bend = vector(.1695+sign*.2955,1.056,.500).applyQuaternion(q).add(shift);
      const tip = vector(.1695+sign*.285,1.005,.617).applyQuaternion(q).add(shift);
      const axis = bend.clone().sub(tip).normalize();
      const center = tip.clone().lerp(bend,.5);
      const hole = (female?vector(0,0,0):vector(0,-.007,-.009)).applyMatrix4(grip);
      peak('centerMm',1000*hole.distanceTo(center));
      peak('axisDeg',thumb.clone().transformDirection(grip).angleTo(axis)*180/Math.PI);
      const u = axis.clone().cross(vector(1,0,0)).normalize();
      const v = axis.clone().cross(u);
      const sectors = new Set();
      const delta = vector();
      for (const index of vertices) {
        delta.fromArray(points,3*index).sub(center);
        if (Math.abs(delta.dot(axis))>.035) continue;
        const a=delta.dot(u), b=delta.dot(v);
        const radius=Math.hypot(a,b);
        if (radius>.012 && radius<.032) {
          sectors.add(Math.floor((Math.atan2(a,b)+Math.PI)*6/Math.PI)%12);
        }
      }
      peak('emptySectors',12-sectors.size);
      const rest = (x,y,z,k) => vector(sign*x,y,z).multiplyScalar(height).applyMatrix4(arm[k]);
      const shoulder = female?rest(.081,.795,-.039,0):rest(.106,.782,-.029,0);
      const elbow = female?rest(.132,.646,-.035,1):rest(.162,.641,-.032,1);
      const wrist = female?rest(.184,.541,0,3):rest(.212,.52,-.004,3);
      const pivot = vector(0,0,0).applyMatrix4(grip);
      peak('wristGapMm',1000*wrist.distanceTo(vector(0,-.09,-.015).applyMatrix4(grip)));
      peak('bendDeg',wrist.clone().sub(elbow).angleTo(pivot.clone().sub(wrist))*180/Math.PI);
      peak('openEdges',boundary.filter(v=>vector().fromArray(points,v*3).distanceTo(wrist)<.045).length);
      const joints = {shoulder,elbow,wrist,hole};
      const rotations = arm.map(m=>q.clone().setFromRotationMatrix(m).normalize());
      if (prev) {
        for (const k in joints) peak(k+'StepMm',1000*joints[k].distanceTo(prev.joints[k]));
        rotations.forEach((r,i)=>peak('stepDeg',r.angleTo(prev.rotations[i])*180/Math.PI));
      }
      prev = {joints,rotations};
    }
    output.push(stats);
  }
  return output;
}

(async()=>{
  const browser=await chromium.launch({executablePath:process.env.CHROME,args:['--enable-unsafe-swiftshader']});
  try {
    const p=await browser.newPage({offline:true});
    await p.addInitScript(()=>window.Bench={postMessage(){}});
    const rows=[];
    for (const sex of ['male','female']) {
      await p.goto(pathToFileURL((process.argv[2]||'assets/motion-b')+'/index.html').href);
      rows.push(...await p.evaluate(measure,sex));
    }
    console.table(rows);
    for (const r of rows) {
      assert.equal(r.frames,102);
      assert(r.centerMm<1 && r.axisDeg<1 && r.openEdges===0 && r.emptySectors<=1);
      assert(r.wristGapMm<1 && r.bendDeg<40 && r.stepDeg<10);
      assert(Math.max(r.shoulderStepMm,r.elbowStepMm,r.wristStepMm,r.holeStepMm)<40);
    }
  } finally {await browser.close();}
})();
