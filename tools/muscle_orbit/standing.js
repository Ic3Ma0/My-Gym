// Offline bake only. Keep the base mesh used by all 15 exercises intact.
const fs = require('node:fs'), vm = require('node:vm');
const {execFileSync} = require('node:child_process');
const assert = require('node:assert/strict');
process.chdir(__dirname + '/../..');
const revision = '1ac8719b41d67a8a32d9be06f58bf1b9ef29e3c6';
const prototype = name => execFileSync('git', ['show',
  revision + ':design/exercise-motion/figure-detail/' + name + '.js'], {encoding:'utf8'});
global.window = global;
global.devicePixelRatio = 1;
global.document = {createElement:()=>({getContext:()=>({
  createRadialGradient:()=>({addColorStop(){}}),fillRect(){}
})})};
for (const name of ['muscle-orbit/mesh', ...['three','motion','legs','grip','rig','equipment','scene'].map(x=>'bench-motion/'+x)])
  vm.runInThisContext(fs.readFileSync('assets/'+name+'.js','utf8'));
T.WebGLRenderer = class {setPixelRatio(){}};
const body = createPress({}, vertices, indices, 'curl', 'ez');
// Restore the complete resting hands, skipping only the grip-specific cuff.
const code = prototype('anatomy');
assert(code.includes('cuff.push(i)'));
vm.runInThisContext(code.replace('cuff.push(i)', 'return'));
const source = new T.BufferGeometry();
source.setIndex(new T.BufferAttribute(new Uint16Array(Uint8Array.from(atob(indices), c=>c.charCodeAt(0)).buffer),1));
body.rig.forEach((v,i)=>{
  v.cut=false;
  body.pos.set([v.x,v.y,v.z],3*i);
});
source.setAttribute('position',new T.BufferAttribute(body.pos,3));
// The action rig relaxes the shoulder and elbow transitions before refinement.
const neighbors = new Map();
for (const [i, v] of body.rig.entries()) {
  if ((Math.abs(v.x)>.065 && v.y>.70 && v.y<.83) ||
      (v.arm>0 && v.elbow>0 && v.elbow<1)) neighbors.set(i,new Set());
}
const faces=source.index.array;
for(let k=0;k<faces.length;k+=3)for(let j=0;j<3;j++) {
  const a=faces[k+j],b=faces[k+(j+1)%3];
  neighbors.get(a)?.add(b);
  neighbors.get(b)?.add(a);
}
for(let pass=0;pass<3;pass++){
  const old=body.pos.slice();
  for(const [i,ns] of neighbors)if(ns.size)for(let j=0;j<3;j++){
    let sum=0;
    for(const n of ns)sum+=old[n*3+j];
    body.pos[3*i+j]+=.48*(sum/ns.size-old[3*i+j]);
  }
}
source.computeVertexNormals();
for (const a of body.arms) {
  a.shoulder.set(.11*a.side,.777,.012);
  a.elbow.set(.149*a.side,.620,.022);
}
const skin=refine(body,source,'curl');
skin.pose(0,false);
const {geo,rest,pos}=skin;
const original=pos.slice();
// Unbend the wrist first, then ease the forearm toward vertical.
// Blend across each joint and move the entire palm and fingers together.
for (let i=0; i<rest.length; i++) {
  const k=3*i, side=Math.sign(pos[k]);
  let x=Math.abs(pos[k]), y=pos[k+1];
  if(x<.116 || y<.39 || y>.615)continue;
  function rotate(cx,cy,degrees,span) {
    const t=Math.max(0,Math.min(1,(cy+span-y)/(2*span)));
    const angle=degrees*Math.PI/180*t*t*(3-2*t);
    const c=Math.cos(angle),s=Math.sin(angle);
    [x,y]=[cx+(x-cx)*c-(y-cy)*s,cy+(x-cx)*s+(y-cy)*c];
  }
  rotate(.170,.534,14,.031);
  rotate(.156,.588,-5,.027);
  pos[k]=side*x;
  pos[k+1]=y;
}
// Relaxed pectoral plane. Blend from the sternum toward the upper arm.
// Measurements in thousandths of standing height. Fade into the clavicle and ribs.
const ease=(a,b,value)=>{
  const u=Math.max(0,Math.min(1,(value-a)/(b-a)));
  return u*u*(3-2*u);
};
const bell=u=>Math.exp(-u*u);
for (let k=0;k<pos.length;k+=3) {
  const x=Math.abs(pos[k])*1000,y=pos[k+1]*1000,z=pos[k+2]*1000;
  if (x>=96 || y<=690 || y>=819 || z<26) continue;
  const lower=707+7*bell(x/20)+18*ease(40,107,x);
  const weight=ease(690,713,y)*ease(819,781,y)*ease(96,75,x)*ease(26,62,z);
  const ribs=78-.00145*x*x-.00000023*x**4;
  const slope=ease(731,831,y);
  const fan=ease(lower-17,lower+23,y)*ease(822,750,y)*(1-.76*bell(x/13));
  const plane=ribs-25*slope+fan*(8+.115*x)-2*bell(x/7);
  pos[k+2]+=.001*weight*.73*(plane-z);
}
geo.computeVertexNormals();

// A few overlapping folds in the source have inward normals. Use the
// surrounding chest surface for those vertices to avoid isolated glints.
const normals=geo.attributes.normal.array;
const surface=[];
for(let k=0;k<pos.length;k+=3){
  if(Math.abs(pos[k])<.078 && pos[k+1]>.703 && pos[k+1]<.75 && pos[k+2]>.07)
    surface.push(k);
}
const raw=normals.slice();
for(const k of surface){
  const radius=Math.hypot(Math.abs(pos[k])-.059,pos[k+1]-.724);
  if(radius>=.018)continue;
  const sum=new T.Vector3();
  for(const j of surface){
    const dist=Math.hypot(pos[j]-pos[k],pos[j+1]-pos[k+1],pos[j+2]-pos[k+2]);
    if(dist<.006 && raw[j+2]>.2)
      sum.addScaledVector(new T.Vector3().fromArray(raw,j),ease(.006,0,dist));
  }
  assert(sum.z>0);
  sum.normalize().lerp(new T.Vector3().fromArray(raw,k),ease(.011,.018,radius))
    .normalize().toArray(normals,k);
}

// Check the finished mesh. Below the wrist blend, every finger should
// undergo the same rigid rotation, including the thumb.
for (const side of [-1,1]) {
  // Compare the relaxed chest to the source bulge at equal height.
  function depth(points,x){
    let z=0;
    for(let k=0;k<points.length;k+=3){
      if(Math.abs(side*points[k]-x)<.003 && Math.abs(points[k+1]-.744)<.004)
        z=Math.max(z,points[k+2]);
    }
    assert(z>.075);
    return z;
  }
  const mid=depth(pos,.05);
  assert(mid<depth(original,.05)-.004);
  assert(Math.abs(mid-depth(pos,.03))<.002);
  assert(mid-depth(pos,.07)<.006);
  function center(y) {
    const xs=[];
    for(let k=0;k<pos.length;k+=3){
      const x=side*pos[k];
      if(x>.116 && Math.abs(pos[k+1]-y)<.003)xs.push(x);
    }
    assert(xs.length>20);
    return (Math.min(...xs)+Math.max(...xs))/2;
  }
  const offset=Math.abs(center(.440)-center(.530));
  assert(offset<.010,'hand deviates from wrist');
  const angle=side*9*Math.PI/180;
  const c=Math.cos(angle),s=Math.sin(angle);
  let anchor, samples=0;
  for(let k=0;k<pos.length;k+=3) {
    if(side*original[k]<.116 || original[k+1]<.39 || original[k+1]>.50)continue;
    anchor ??= k;
    const dx=original[k]-original[anchor],dy=original[k+1]-original[anchor+1];
    assert(Math.abs(pos[k]-pos[anchor]-(dx*c-dy*s))<1e-6);
    assert(Math.abs(pos[k+1]-pos[anchor+1]-(dx*s+dy*c))<1e-6);
    assert.equal(pos[k+2],original[k+2]);
    samples++;
  }
  assert(samples>1000);
  console.log('wrist',side,'offset',offset,'rigid hand vertices',samples);
}
const profile=vm.runInThisContext('(function(module){'+prototype('contour')+';return module.exports})({})');
const result=profile(skin,body.arms[1])();
console.log(result);
assert(result.dent<.001 && result.peak>.034);
// Sample the final surface in the same five elbow bands as form-check.js.
for (const side of [-1,1]) {
  const areas=[];
  for (const y of [.610,.615,.620,.625,.630]) {
    const band=rest.flatMap((v,i)=>v.arm===1 && Math.sign(v.x)===side && Math.abs(v.y-y)<.0035 ? [i] : []);
    const span=j=>{
      const values=band.map(i=>pos[3*i+j]);
      return Math.max(...values)-Math.min(...values);
    };
    assert(span(2)>.036 && span(0)>.036);
    areas.push(span(2)*span(0)*Math.PI/4);
  }
  const ratio=Math.min(...areas)/Math.max(...areas);
  console.log('elbow',side,'minimum area ratio',ratio);
  assert(ratio>.63);
}
const packed=new Int16Array(rest.length*8);
for(const [slot,light] of [[6,true],[7,false]]){
  skin.tint(light,false,false);
  rest.forEach((p,i)=>{
    const k=8*i;
    for(let j=0;j<3;j++){
      packed[k+j]=Math.round(pos[i*3+j]*30000);
      packed[k+j+3]=Math.round(geo.attributes.normal.array[3*i+j]*30000);
    }
    packed[k+slot]=Math.round(geo.attributes.color.getX(i)*30000);
  });
}
assert(pos.every(Number.isFinite));
assert(geo.index.array instanceof Uint32Array);
console.log('vertices',rest.length,'faces',geo.index.count/3);
const encode=a=>Buffer.from(a.buffer).toString('base64');
fs.writeFileSync('assets/muscle-orbit/standing.js',
  "// Generated by tools/muscle_orbit/standing.js\nconst vertices='"+encode(packed)+"', indices='"+encode(geo.index.array)+"';\n");
