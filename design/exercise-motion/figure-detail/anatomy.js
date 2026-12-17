// Subdivide the posed production skin. Original indices stay in the prefix so
// the existing post-relaxation ring tests can sample exactly the same tissue.
function refine(model, source, family) {
  const edges=new Map(), ends=[], faces=[], rest=model.rig.slice();
  const N=rest.length, index=source.index.array;
  function split(a,b) {
    const key=Math.min(a,b)*N+Math.max(a,b);
    if(edges.has(key))return edges.get(key);
    const i=rest.length,v={};
    for(const k of ['x','y','z','arm','ao'])v[k]=(rest[a][k]+rest[b][k])*.5;
    rest.push(v); edges.set(key,i); ends.push(a,b);
    return i;
  }
  for(let i=0;i<index.length;i+=3){
    const a=index[i],b=index[i+1],c=index[i+2];
    const d=split(a,b),e=split(b,c),f=split(c,a);
    faces.push(a,d,f,d,b,e,f,e,c,d,e,f);
  }
  const pairs=Uint32Array.from(ends);
  const geo=new T.BufferGeometry(), count=rest.length;
  const pos=new Float32Array(count*3),colors=new Float32Array(count*3);
  geo.setAttribute('position',new T.BufferAttribute(pos,3));
  geo.setAttribute('color',new T.BufferAttribute(colors,3));
  geo.setIndex(faces);
  const g=x=>Math.exp(-x*x),sat=x=>Math.max(0,Math.min(1,x));
  function smooth(a,b,x){const f=sat((x-a)/(b-a));return f*f*(3-2*f)}
  const curl=family==='curl',press=family==='press',row=family==='row';
  // Local bind coordinates in thousandths of height. Carry fields with the
  // skin, never with the camera. Each contraction is a blend between a long
  // belly and a shorter, higher one, with tapered tendon attachments.
  const relaxed=new Float32Array(count),contracted=new Float32Array(count);
  const pigment=new Float32Array(count),target=new Float32Array(count);
  const slide=new Float32Array(count),cloth=new Float32Array(count);
  rest.forEach(({x,y,z,arm,ao},i)=>{
    const u=Math.abs(x)*1000,h=y*1000,d=z*1000;
    const band=(a,b,c,e)=>smooth(a,b,h)*smooth(e,c,h);
    const body=1-arm,front=smooth(19,54,d)*body,back=smooth(3,-31,d)*body;
    const armFront=arm*smooth(5,34,d);
    const ridge=(x,y,w,l)=>g((u-x)/w)*g((h-y)/l);
    const delta=u-(149-(h-620)*.25);
    const inside=g((delta+2)/34);
    const biceps=armFront*inside*band(633,666,720,760);
    const tri=arm*smooth(13,-12,d)*band(628,676,716,757);
    const fore=arm*band(515,557,592,615);
    const cap=smooth(75,118,u)*band(694,758,796,828)*g((u-113)/45);
    const pecLine=705+8*g((u-7)/16)+.004*(u-36)**2;
    const chest=front*smooth(0,11,u)*smooth(105,76,u)*smooth(-8,11,h-pecLine)*smooth(804,767,h+.0019*(u-41)**2);
    const sternum=front*band(689,723,765,806)*g(u/6);
    const lat=back*smooth(14,48,u)*smooth(109,80,u)*band(554,645,730,769);
    const blade=back*band(685,732,762,805);
    const lumbar=back*band(557,596,745,793);
    const waist=body*band(515,571,606,688)*smooth(42,81,u);
    const abs=front*band(545,586,673,708);
    const serratus=front*ridge(67,669,17,43);
    const clothMask=body*band(354,362,541,548);
    cloth[i]=clothMask;
    const leg=body*band(77,132,320,444);
    const edge=body*(g((h-364)/5)+g((h-541)/5));
    const fixed=
      6.8*cap-1.4*arm*g((h-740+delta*.75)/7)*smooth(0,33,d)+
      4.2*tri+fore*(2.9+2.7*g((delta-10+.2*(h-560))/12))+
      1.8*arm*g((h-620)/21)+
      4.8*body*ridge(74,717,31,71)-4.6*waist+
      1.9*front*g((h-793+.13*u)/6)*smooth(88,65,u)-1.7*sternum+
      abs*(3.3*g((u-21)/18)*(.67+.33*Math.cos(.181*(h-683)))-1.1*g(u/5))+
      1.6*serratus*Math.cos((h+.63*u)*.26)+
      leg*(3.8*g((h-179)/55)+5.1*g((h-333)/46))+
      clothMask*(3.3+.7*Math.cos(.29*u+.13*h))+1.2*edge;
    function sculpt(t){
      const flex=curl?t:row?.75*t:.24*(1-t);
      const squeeze=press?t:0,retract=row?t:0;
      const peak=5.8+10.8*flex;
      const belly=biceps*(2.6+peak*g((h-688-9*flex)/(52-19*flex)));
      const pec=chest*(5.7+(5.4+5*squeeze)*g((h-740-7*squeeze)/32)*g((u-48+12*squeeze)/46));
      const upper=body*ridge(66,768,38,23)*smooth(8,44,d);
      const shoulder=cap*(press?2.6*t:row?2.4*t*smooth(18,-13,d):.8*t);
      const scapula=blade*(5.1+6.2*retract)*g((u-58+16*retract+.25*(h-742))/20);
      const spine=lumbar*(2.8*g((u-14)/10)-2*g(u/6));
      const wing=lat*(4.6+(4+5.7*retract*smooth(643,712,h))*g((u-66+6*retract-.22*(h-687))/27));
      const trap=back*band(674,743,785,835)*g((u-18-.56*(h-738))/19)*(4+4*retract);
      const dorsal=press?0:scapula+wing+trap+spine;
      return .001*(fixed+belly+pec+3*upper+shoulder+dorsal+(press?3*t*tri:0));
    }
    relaxed[i]=sculpt(0);contracted[i]=sculpt(1);
    slide[i]=Math.sign(x)*(press?-.005*chest:row?-.009*blade*ridge(55,751,30,49):0);
    target[i]=sat(curl?biceps:press?chest+.17*cap:lat+.41*blade*ridge(54,733,31,42));
    pigment[i]=(.88+.12*sat(ao))*(1-.087*sternum-.09*edge-.06*lumbar*g(u/5)-
      .07*front*g((h-pecLine)/5)*smooth(94,65,u));
  });
  const spindleMask=target.slice();
  if(curl)rest.forEach(({x,y,z,arm},i)=>{
    const width=Math.abs(x)-(.149-(y-.620)*.25);
    spindleMask[i]=arm*smooth(.008,.035,z)*smooth(.643,.684,y)*
      smooth(.760,.711,y)*g(width/.032);
  });
  function tint(light,active,previous){
    for(let i=0;i<count;i++){
      const a=active?(previous?target:spindleMask)[i]:0, k=i*3;
      const tone=light?.895:.54, fabric=light?.30:.265;
      const v=(tone+(fabric-tone)*cloth[i])*pigment[i];
      colors[k]=v*(1-a)+a*(light?.88:.80);
      colors[k+1]=v*1.006*(1-a)+a*(light?.764:.685);
      colors[k+2]=v*1.02*(1-a)+a*(light?.56:.49);
    }
    geo.attributes.color.needsUpdate=true;
  }
  // Very short edges on the chest amplify small differences in normals.
  // Average only those local patches, never the elbow or the contact zones.
  const patch=new Map();
  rest.forEach(({x,y,z},i)=>{
    if(Math.abs(Math.abs(x)-.054)<.023&&y>.708&&y<.757&&z>.059)patch.set(i,[]);
  });
  for(let i=0;i<faces.length;i+=3){
    for(let j=0;j<3;j++)patch.get(faces[i+j])?.push(3*faces[i+(j+1)%3]);
  }
  const work=pos.slice();
  const cuff=[];
  rest.forEach((v,i)=>{if(!v.cut&&v.arm===1&&v.y<.534)cuff.push(i)});
  const wrist=new T.Vector3();
  // Shape the anterior skin once in the upper-arm frame. Projecting the
  // old normal-offset bulge would retain its longitudinal fold, so start
  // with the undecorated solver surface, including the elbow sweep.
  const bellyIds=[];
  if(curl)rest.forEach((p,i)=>{
    if(!p.cut&&p.arm>.45&&p.y>.633&&p.y<.767)bellyIds.push(i);
  });
  const pa=new T.Vector3(),pb=new T.Vector3(),point=new T.Vector3();
  function reshape(flex){
    const axes=model.arms.map(({elbow,shoulder})=>{
      const along=shoulder.clone().sub(elbow).normalize();
      const front=new T.Vector3(0,0,1).projectOnPlane(along).normalize();
      return {along,front,side:along.clone().cross(front),elbow};
    });
    for(const i of bellyIds){
      const p=rest[i],k=3*i,m=2*(i-N);
      const {along,front,side,elbow}=axes[+(p.x>0)];
      pa.fromArray(model.pos,i<N?k:pairs[m]*3);
      pb.fromArray(model.pos,i<N?k:pairs[m+1]*3);
      point.lerpVectors(pa,pb,.5).sub(elbow);
      const h=point.dot(along),x=point.dot(side),z=point.dot(front);
      const r=Math.hypot(x,z);
      const mix=smooth(.633,.640,p.y)*smooth(.019,.041,h)*smooth(.767,.730,p.y)*
        smooth(.45,.94,p.arm)*smooth(-.68,.39,z/r);
      if(!mix)continue;
      const u=sat((h-.014)/.144);
      const spindle=Math.sin(Math.PI*u)**(1.5+1.3*flex);
      // At deep flexion the inner elbow arc occupies more of this span.
      // Start narrower there and let the tendon flow into the muscle.
      const tendon=.002*flex*flex*(1-smooth(.022,.060,h));
      const radius=.0215+.007*u+(.014+.010*flex)*spindle-tendon;
      const width=.024+.009*Math.sin(Math.PI*u);
      point.copy(elbow).addScaledVector(along,h)
        .addScaledVector(side,width*x/r).addScaledVector(front,radius*z/r);
      pa.fromArray(pos,k).lerp(point,mix).toArray(pos,k);
    }
  }
  function pose(t,previous){
    const raw=model.pos,n=source.attributes.normal.array;
    for(let i=0;i<count;i++){
      const k=i*3,dist=relaxed[i]+t*(contracted[i]-relaxed[i]);
      const m=2*(i-N),a=i<N?k:pairs[m]*3,b=i<N?k:pairs[m+1]*3;
      // Quadratic edge correction from the tangent planes at both ends.
      const lift=i<N||rest[i].y<.065?0:Math.max(-.001,Math.min(.001,
        ((raw[a]-raw[b])*(n[a]-n[b])+(raw[a+1]-raw[b+1])*(n[a+1]-n[b+1])+
         (raw[a+2]-raw[b+2])*(n[a+2]-n[b+2]))*.1));
      for(let j=0;j<3;j++)pos[k+j]=.5*(raw[a+j]+raw[b+j]+(n[a+j]+n[b+j])*(dist+lift));
      pos[k]+=slide[i]*t;
      // Keep contact surfaces at the bench pad after adding curvature.
      if(press&&rest[i].arm<.1&&Math.abs(pos[k])<.081&&pos[k+2]<-.024&&pos[k+2]>-.52)
        pos[k+1]=Math.max(.215,pos[k+1]);
    }
    if(curl&&!previous)reshape(t);
    // Round the narrowing cut in handle space. The final ring stays
    // inside the heel while the exposed radius matches the palm arch.
    const inverses=model.arms.map(b=>b.grip.quaternion.clone().invert());
    for(const i of cuff){
      const a=+(rest[i].x>0),g=model.arms[a].grip;
      wrist.fromArray(pos,i*3).sub(g.position).applyQuaternion(inverses[a]);
      const r=Math.hypot(wrist.x,wrist.z);
      const match=smooth(-.063,-.041,wrist.y);
      const radius=.0148+.001*smooth(-.041,-.028,wrist.y)-.006*smooth(-.031,-.022,wrist.y);
      const scale=1+match*(radius/Math.max(.001,r)-1);
      wrist.x*=scale;
      wrist.z*=scale*.94+.06;
      wrist.applyQuaternion(g.quaternion).add(g.position).toArray(pos,i*3);
    }
    for(let pass=0;pass<5;pass++){
      for(const [i,ns] of patch)if(ns.length)for(let k=0;k<3;k++){
        let sum=0;
        for(const n of ns)sum+=pos[n+k];
        work[i*3+k]=.51*pos[i*3+k]+.49*sum/ns.length;
      }
      for(const [i,ns] of patch)if(ns.length)for(let k=0;k<3;k++)pos[i*3+k]=work[i*3+k];
    }
    geo.attributes.position.needsUpdate=true;
    geo.computeVertexNormals();
    // Fade the normals on both parts toward the same radial wrist frame.
    const normal=geo.attributes.normal,radial=new T.Vector3();
    for(const i of cuff){
      const a=+(rest[i].x>0),g=model.arms[a].grip;
      wrist.fromArray(pos,i*3).sub(g.position).applyQuaternion(inverses[a]);
      radial.set(wrist.x,0,wrist.z).normalize().applyQuaternion(g.quaternion);
      const mix=smooth(-.043,-.031,wrist.y);
      wrist.fromBufferAttribute(normal,i).lerp(radial,mix).normalize();
      normal.setXYZ(i,wrist.x,wrist.y,wrist.z);
    }
  }
  return {geo,pose,tint,rest,pos,pairs};
}
