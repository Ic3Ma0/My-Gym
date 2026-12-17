// Invoked by verify.py, never loaded by the preview.
() => {
  const assert=(v,m)=>{if(!v)throw Error(m)};
  const near=(x,y)=>Math.abs(x-y)<1e-6;
  const deg=180/Math.PI;
  const ranges={};
  const sample=(key,value)=>{
    const [lo,hi]=ranges[key]||[Infinity,-Infinity];
    ranges[key]=[Math.min(lo,value),Math.max(hi,value)];
  };
  let scene;
  const Scene=T.Scene;
  T.Scene=class extends Scene {constructor(){super();scene=this}};
  const bones=[];
  const solve=pressRig.solve;
  pressRig.solve=(a,t,b)=>{solve(a,t,b);bones[+(b.side>0)]=b};
  const probe=createPress(document.createElement('canvas'));
  const body=scene.children.find(o=>o.geometry?.attributes.color);
  const points=body.geometry.attributes.position;
  const v=new T.Vector3(),local=new T.Vector3();
  const poses=[];
  // Follow actual forearm vertices in the cuff immediately above the palm seam.
  const raw=new Int16Array(Uint8Array.from(atob(vertices),c=>c.charCodeAt(0)).buffer);
  const cuff=[[],[]];
  for(let i=0;i<points.count;i++){
    const x=raw[7*i]/30000,y=raw[7*i+1]/30000;
    if(Math.abs(x)>.13 && y>.515 && y<.525)cuff[+(x>0)].push(i);
  }
  let prevAlong=Infinity;
  for(let angle=0;angle<=45;angle+=5){
    const s=Math.sin(angle/deg),c=Math.cos(angle/deg);
    let previous;
    for(const [phase,t] of [['descending',.65],['bottom',0],['pressing',.4],['top',1]]){
      probe.pose(angle,t);
      const [left,right]=bones;
      const {shoulder,elbow,grip}=right;
      const arm=elbow.clone().sub(shoulder),fore=grip.position.clone().sub(elbow);
      for(let k=0;k<2;k++){
        const wrist=new T.Vector3();
        for(const i of cuff[k])wrist.add(v.fromBufferAttribute(points,i));
        wrist.multiplyScalar(1/cuff[k].length);
        const {grip,elbow}=bones[k];
        const direction=grip.position.clone().sub(elbow).normalize();
        const offAxis=wrist.clone().sub(elbow).cross(direction).length();
        sample('mesh wrist offset',offAxis);
        assert(wrist.y>elbow.y && wrist.y<grip.position.y && offAxis<.007,'wrist '+offAxis);
      }
      const opening=arm.clone().negate().angleTo(fore)*deg;
      const delta=grip.position.clone().sub(shoulder);
      const along=delta.z*c-delta.y*s;
      const point=[angle,phase,opening,along,grip.position.x,delta.y,delta.z];
      poses.push(point);
      assert(near(arm.length(),.162)&&near(fore.length(),.143),'bone drift '+point);
      if(phase==='bottom'){
        assert(near(fore.y,.143)&&along<prevAlong,'bottom '+point);
        prevAlong=along;
        sample('bottom elbow deg',opening);
      }
      if(phase==='top'){
        assert(Math.hypot(delta.x,delta.z)<1e-6 && opening>174 && opening<180,'top '+point);
        sample('top elbow deg',opening);
      }
      for(const k of ['shoulder','elbow','grip']){
        const l=k==='grip'?left.grip.position:left[k],r=k==='grip'?right.grip.position:right[k];
        assert(near(l.x,-r.x)&&near(l.y,r.y)&&near(l.z,r.z),'symmetry '+point);
      }
      const inverses=bones.map(({grip})=>grip.quaternion.clone().invert());
      let floor=1,back=1,hip=1,head=1,clearance=1,bench=1;
      const wrists=[1,1];
      for(let i=0;i<points.count;i++){
        v.fromBufferAttribute(points,i);
        if(!v.lengthSq())continue;
        const {x,y,z}=v;
        const h=(y-.215)*c+z*s,d=(y-.215)*s-z*c;
        floor=Math.min(floor,y);
        if(Math.abs(x)<.074 && d>.19 && d<.325)back=Math.min(h,back);
        if(Math.abs(x)<.07 && z>.012 && z<.15)hip=Math.min(hip,y-.223);
        if(d>.385 && d<.5 && Math.abs(x)<.06)head=Math.min(head,h-.027);
        if(Math.abs(x)<.078 && d>.04 && d<.505)bench=Math.min(bench,h);
        const k=+(x>0);
        local.copy(v).sub(bones[k].grip.position).applyQuaternion(inverses[k]);
        wrists[k]=Math.min(wrists[k],local.length());
        // Distance to a conservative solid cylinder enclosing each plate and cap.
        const axial=Math.abs(Math.abs(local.x)-.068)-.027;
        const radial=Math.hypot(local.y,local.z)-.057;
        clearance=Math.min(clearance,Math.max(axial,radial));
      }
      for(const [name,value] of Object.entries({floor,back,hip,head,bench,clearance}))sample(name,value);
      assert(Math.abs(floor)<.001&&Math.abs(back)<.004&&Math.abs(hip)<.004&&Math.abs(head)<.006&&bench>-.003,
        'support '+JSON.stringify({point,head,bench,hip,floor,back}));
      assert(clearance>0&&Math.max(...wrists)<.03,'contact '+point);
    }
    // Dense forward sweep: no reversals, plate contact, sudden drift or lockout.
    for(let step=0;step<=200;step++){
      solve(angle,step/200,bones[1]);
      const {grip,elbow}=bones[1];
      const p=grip.position, n=p.clone().sub(elbow).normalize();
      const axis=new T.Vector3(1,0,0).applyQuaternion(grip.quaternion);
      const gap=2*(p.x-.095*Math.abs(axis.x)-.057*Math.hypot(axis.y,axis.z));
      assert(gap>0&&Math.abs(n.dot(axis))<1e-6,'bells '+angle);
      sample('gap',gap);
      sample('forearm tilt deg',Math.acos(Math.min(1,n.y))*deg);
      if(previous)assert(p.x<previous.x&&p.z<previous.z&&p.y>previous.y&&p.distanceTo(previous)<.0025,
        'reversal '+angle+' '+step);
      previous=p.clone();
    }
  }
  return {poses,ranges};
}
