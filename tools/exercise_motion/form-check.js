// Read actual smoothed mesh rings rather than inferring volume from bone lengths.
module.exports=function formCheck(model,family){
  const V=T.Vector3;
  const curl=family==='curl';
  if(!curl && family!=='raise')return ()=>{};
  const bands=[.610,.615,.620,.625,.630].map(y=>{
    const ids=[];
    model.rig.forEach((p,i)=>{
      if(p.arm===1 && p.side===1 && Math.abs(p.y-y)<.0035)ids.push(i);
    });
    return ids;
  });
  const stats={angle:[],projection:[],depth:[],area:[],travel:[],width:[],speed:[]};
  const store=(k,x)=>stats[k].push(x);
  let origin,previous,first;
  const camera=new V(Math.sin(.56)*Math.cos(.3),Math.sin(.3),Math.cos(.56)*Math.cos(.3));
  const project=d=>d.clone().addScaledVector(camera,-d.dot(camera));
  const interior=(a,b)=>180-a.angleTo(b)*180/Math.PI;
  return (frame)=>{
    const {shoulder,elbow,grip}=model.arms[1];
    const u=elbow.clone().sub(shoulder).normalize(),v=grip.position.clone().sub(elbow).normalize();
    const rel=elbow.clone().sub(shoulder);
    origin??=rel.clone();
    store('travel',rel.distanceTo(origin));
    store('angle',interior(u,v));
    if(frame===32)for(const b of model.arms){
      store('projection',interior(project(b.elbow.clone().sub(b.shoulder)),
        project(b.grip.position.clone().sub(b.elbow))));
    }
    const inside=v.clone().sub(u).normalize(),side=u.clone().cross(v).normalize();
    const all=[];
    for(const band of bands){
      const points=band.map(i=>new V().fromArray(model.pos,3*i));
      all.push(...points);
      const span=axis=>{
        const p=points.map(x=>x.dot(axis));
        return Math.max(...p)-Math.min(...p);
      };
      const depth=span(inside),width=span(side);
      store('depth',depth);
      store('width',width);
      store('area',depth*width*Math.PI/4);
    }
    if(previous)store('speed',Math.max(...all.map((p,i)=>p.distanceTo(previous[i]))));
    first??=all;
    if(frame===64 && all.some((p,i)=>p.distanceTo(first[i])>1e-7))throw Error('elbow loop seam');
    previous=all;
    if(frame!==64)return;
    const low=k=>Math.min(...stats[k]),high=k=>Math.max(...stats[k]);
    if(process.env.FORM_STATS)console.log(family,...Object.keys(stats).map(k=>k+'='+low(k).toFixed(5)+'..'+high(k).toFixed(5)));
    // Artistic tolerances for this mesh, not exercise prescriptions. An
    // elliptical area proxy catches the loss of depth even when width grows.
    const errors=[];
    if(curl){
      if(low('depth')<.036 || low('area')/high('area')<.63)errors.push('collapsed elbow section');
      if(high('travel')<.009 || high('travel')>.03)errors.push('upper arm excursion');
    }else{
      if(low('angle')<140 || high('angle')>159)errors.push('elbow flexion');
      if(high('projection')>153)errors.push('straight arm in default view');
    }
    if(high('speed')>(curl?.006:.016))errors.push('discontinuous surface');
    if(errors.length)throw Error(errors.join(', '));
  };
};
