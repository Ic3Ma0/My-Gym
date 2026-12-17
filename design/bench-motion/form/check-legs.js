// Exercise the same leg rig and the final rendered buffers, including both shoes.
() => {
  const raw=new Int16Array(Uint8Array.from(atob(vertices),c=>c.charCodeAt(0)).buffer);
  const assert=(ok,msg)=>{if(!ok)throw Error(msg)};
  let scene,legs;
  const Scene=T.Scene, makeRig=createLegRig;
  T.Scene=class extends Scene {constructor(){super();scene=this}};
  createLegRig=surface=>(legs=makeRig(surface));
  const probe=createPress(document.createElement('canvas'));
  T.Scene=Scene;
  createLegRig=makeRig;
  const pos=scene.children.find(o=>o.geometry?.attributes.color).geometry.attributes.position;
  const p=new T.Vector3(),q=new T.Vector3(),prev=new T.Vector3();
  const byAngle=new Map(),samples=[];
  let rest,last,upper,lower,hipStart,kneeStart;
  let maxStep=0,maxSlope=-Infinity,seatGap=0,legError=0,drift=0;
  for(let frame=0;frame<=90;frame++){
    const angle=45-Math.abs(frame-45),a=angle*Math.PI/180,c=Math.cos(a),s=Math.sin(a);
    probe.pose(angle,.5-.5*Math.cos(frame*.16));
    if(!frame){
      rest=pos.array.slice();
      upper=legs.hip.distanceTo(legs.knee);
      lower=legs.ankle.distanceTo(legs.knee);
      hipStart=legs.hip.clone();
      kneeStart=legs.knee.clone();
    }
    legError=Math.max(legError,Math.abs(legs.hip.distanceTo(legs.knee)-upper),
      Math.abs(legs.ankle.distanceTo(legs.knee)-lower));
    const seat=[1,1],floor=[1,1],footCount=[0,0];
    const check=angle%5===0;
    const stored=byAngle.get(angle);
    for(let i=0;i<pos.count;i++){
      const x=raw[7*i]/30000,y=raw[7*i+1]/30000,z=raw[7*i+2]/30000;
      if(y>=.63 || (y>.39 && Math.abs(x)>.111))continue;
      p.fromBufferAttribute(pos,i);
      const side=+(x>0),u=Math.abs(p.x);
      if(last)maxStep=Math.max(maxStep,p.distanceTo(prev.fromArray(last,3*i)));
      if(stored)assert(p.distanceTo(prev.fromArray(stored,3*i))<1e-7,'return path '+angle);
      if(y<.068){
        drift=Math.max(drift,p.distanceTo(prev.fromArray(rest,3*i)));
        floor[side]=Math.min(floor[side],p.y);
        if(p.y<.001)footCount[side]++;
      }
      if(u<.0785 && p.z>=.002 && p.z<=.17){
        assert(p.y>=.223-1e-6,'seat intersection '+angle);
        if(p.z>.014 && p.z<.115)seat[side]=Math.min(seat[side],p.y-.223);
      }
      const d=(p.y-.215)*s-p.z*c;
      if(u<.081 && d>.002)assert((p.y-.215)*c+p.z*s>-.00001,'pad intersection '+angle);
      if(check && y>.37 && y<.61 && z>.025 && Math.abs(x)<.10){
        // A reversal along the front of the shorts caused the old hip fold.
        legs.skin(q,x,y+.0001,z);
        const forward=q.z;
        legs.skin(q,x,y,z);
        maxSlope=Math.max(maxSlope,(forward-q.z)/.0001);
      }
    }
    assert(footCount.every(n=>n>2) && floor.every(h=>Math.abs(h)<.0001),'sole '+floor);
    seatGap=Math.max(seatGap,...seat);
    if(check && !stored){
      byAngle.set(angle,pos.array.slice());
      samples.push([angle,legs.hip.z,legs.knee.z,...seat]);
    }
    last=pos.array.slice();
  }
  const end=samples[samples.length-1];
  assert(end[1]-hipStart.z>.03 && end[2]-kneeStart.z>.025,'static pelvis or knees');
  assert(seatGap<.002 && legError<1e-7 && drift<1e-7,'support '+[seatGap,legError,drift]);
  assert(maxSlope<-.15 && maxStep<.004,'skin '+[maxSlope,maxStep]);
  return {frames:91,seatGap,legError,drift,maxSlope,maxStep,hipTravel:end[1]-hipStart.z,kneeTravel:end[2]-kneeStart.z};
}
