// Coordinates in body heights. +Y up, +Z toward feet, X across bench.
function createPress(canvas) {
  const V = T.Vector3, pi = Math.PI;
  const scene = new T.Scene(), camera = new T.OrthographicCamera(-1,1,1,-1,.01,10);
  const renderer = new T.WebGLRenderer({canvas,antialias:true,alpha:true,preserveDrawingBuffer:true});
  renderer.setPixelRatio(Math.min(devicePixelRatio,2));
  scene.add(new T.HemisphereLight(0xeff4ff,0x838595,1.42));
  function light(x,y,z,power,color) {
    const key = new T.DirectionalLight(color,power);
    key.position.set(x,y,z);
    scene.add(key);
  }
  light(2,4,3,2.05,0xfff6ec);
  light(-2,2,-3,3,0xdde6ff);
  const mat = (color,metalness=.05) => new T.MeshStandardMaterial({color,metalness,roughness:.56});
  const steel=mat(0x697078,.55), rubber=mat(0x24262b), leather=mat(0x41454b);
  const trim=mat(0xbca06b,.38), glove=mat(0xabb0b8);
  function add(parent,geo,material,x=0,y=0,z=0) {
    const obj=new T.Mesh(geo,material);
    obj.position.set(x,y,z);
    parent.add(obj);
    return obj;
  }
  const box=(parent,m,x,y,z,w,h,d,r=.004) =>
    add(parent,new T.RoundedBoxGeometry(w,h,d,3,r),m,x,y,z);
  function axle(parent,m,x,y,z,r,len) {
    const part=add(parent,new T.CylinderGeometry(r,r,len,40),m,x,y,z);
    part.rotation.z=pi/2;
    return part;
  }
  const surface=.215;
  const pad=new T.Group();
  scene.add(pad);
  pad.position.y=surface;
  box(pad,leather,0,-.018,-.269,.162,.036,.534,.012);
  box(pad,leather,0,.009,-.442,.149,.036,.145,.014);
  box(pad,rubber,0,-.04,-.269,.15,.012,.51);
  box(pad,steel,0,-.059,-.265,.032,.03,.46);
  box(scene,leather,0,surface-.014,.086,.157,.044,.168,.012);
  box(scene,rubber,0,surface-.04,.086,.148,.012,.15);
  axle(scene,steel,0,.173,0,.029,.123);
  box(scene,steel,0,.042,-.15,.04,.044,.61);
  box(scene,steel,0,.113,.068,.044,.112,.044);
  box(scene,steel,0,.151,.068,.04,.034,.174);
  const strut=box(scene,steel,0,0,0,.029,1,.029);
  for(const z of [-.41,.142]) {
    box(scene,steel,0,.021,z,.314,.033,.04);
    for(const s of [-1,1]) box(scene,rubber,s*.143,.021,z,.043,.042,.05);
  }
  const shadow=document.createElement('canvas');
  shadow.width=shadow.height=128;
  const ctx=shadow.getContext('2d'), fade=ctx.createRadialGradient(64,64,0,64,64,64);
  fade.addColorStop(0,'#000b'); fade.addColorStop(1,'#0000');
  ctx.fillStyle=fade; ctx.fillRect(0,0,128,128);
  const shade=new T.MeshBasicMaterial({map:new T.CanvasTexture(shadow),transparent:true,depthWrite:false});
  function contact(x,z,w,d) {
    add(scene,new T.PlaneGeometry(w,d),shade,x,0,z).rotation.x=-pi/2;
  }
  contact(0,-.1,.78,1.34);
  for(const z of [-.41,.142]) contact(0,z,.51,.144);
  const arms=[-1,1].map(side=>{
    contact(side*.135,.275,.16,.29);
    const grip=new T.Group();
    scene.add(grip);
    axle(grip,steel,0,0,0,.009,.158);
    for(const s of [-1,1]) {
      axle(grip,rubber,s*.065,0,0,.056,.048);
      axle(grip,leather,s*.066,0,0,.057,.007);
      axle(grip,steel,s*.089,0,0,.042,.003);
      axle(grip,rubber,s*.091,0,0,.037,.003);
      axle(grip,trim,s*.093,0,0,.012,.004);
    }
    box(grip,glove,0,-.006,0,.052,.049,.045,.015);
    for(let i=0;i<4;i++) box(grip,glove,(i-1.5)*.012,.011,.004,.012,.021,.034,.006);
    box(grip,glove,-side*.016,.001,.021,.032,.018,.014,.007).rotation.z=side*.51;
    return {side,grip,shoulder:new V(),elbow:new V(),upper:new T.Quaternion(),lower:new T.Quaternion()};
  });

  const bytes = data => Uint8Array.from(atob(data),c=>c.charCodeAt(0)).buffer;
  const raw=new Int16Array(bytes(vertices)), faces=new Uint16Array(bytes(indices));
  const count=raw.length/7, pos=new Float32Array(count*3), colors=new Float32Array(count*3);
  const geometry=new T.BufferGeometry();
  geometry.setAttribute('position',new T.BufferAttribute(pos,3));
  geometry.setAttribute('color',new T.BufferAttribute(colors,3));
  const smooth=(a,b,v)=>{
    const t=Math.max(0,Math.min(1,(v-a)/(b-a)));
    return t*t*(3-2*t);
  };
  const skin=new T.Color(0xb9bfc7), shorts=new T.Color(0x383d47), shoe=new T.Color(0x676e77);
  const primary=new T.Color(0xe79826), secondary=new T.Color(0x477fae);
  const rig=Array.from({length:count},(_,i)=>{
    const x=raw[7*i]/30000,y=raw[7*i+1]/30000,z=raw[7*i+2]/30000;
    const u=Math.abs(x), side=Math.sign(x);
    const limb=u>.096+.022*(1-smooth(.51,.68,y)) && y>.39;
    const armWeight=smooth(.071,.118,u)*smooth(.85,.805,y);
    const arm=+limb+(armWeight-(+limb))*smooth(.699,.739,y);
    const base=(limb?skin:y<.064?shoe:y>.354 && y<.56?shorts:skin);
    const pec=smooth(.024,.055,z)*smooth(.718,.737,y)*smooth(.806,.778,y)
      *smooth(.097,.074,u)*smooth(.001,.012,u);
    const delt=smooth(.081,.116,u)*smooth(.724,.765,y)*smooth(.83,.805,y);
    const tri=arm*smooth(.626,.665,y)*smooth(.754,.717,y)*smooth(.018,-.006,z);
    return {x,y,z,side,arm,base,pec,delt,tri,ao:.39+.61*raw[7*i+6]/30000,
      elbow:smooth(.647,.59,y),cut:limb && y<.504};
  });
  const keep=[];
  for(let k=0;k<faces.length;k+=3){
    const a=faces[k],b=faces[k+1],c=faces[k+2];
    if(!rig[a].cut&&!rig[b].cut&&!rig[c].cut) keep.push(a,b,c);
  }
  geometry.setIndex(keep);
  const body=add(scene,geometry,new T.MeshStandardMaterial({vertexColors:true,roughness:.74}));
  body.frustumCulled=false;
  const p=new V(),q=new V(),r=new V(),tint=new T.Color();
  const restUpper=new V(),restLower=new V(),dir=new V();
  let centerY;
  function pose(angle,lift) {
    centerY=.30+.075*angle/45;
    const a=angle*pi/180, c=Math.cos(a), s=Math.sin(a);
    pad.rotation.x=a;
    const anchor=new V(0,-.068,-.354).applyAxisAngle(new V(1,0,0),a).add(pad.position);
    const foot=new V(0,.054,-.407);
    strut.position.lerpVectors(anchor,foot,.5);
    strut.scale.y=anchor.distanceTo(foot);
    strut.quaternion.setFromUnitVectors(new V(0,1,0),anchor.sub(foot).normalize());
    function torso(v,x,y,z) {
      return v.set(x,surface+(z+.054)*c+(y-.5)*s,(.5-y)*c+(z+.054)*s);
    }
    for(const {side,shoulder,elbow,upper,lower,grip} of arms) {
      torso(shoulder,.11*side,.777,.012);
      const arc=-.14+lift*1.64;
      dir.set(side*.9*Math.cos(arc),Math.sin(arc),.436*Math.cos(arc)).normalize();
      elbow.copy(shoulder).addScaledVector(dir,.162);
      upper.setFromUnitVectors(restUpper.set(side*.039,.01,.157).normalize(),dir);
      dir.set(-side*.118*lift,1,.025*(1-lift)).normalize();
      lower.setFromUnitVectors(restLower.set(side*.022,.006,.11).normalize(),dir);
      grip.position.copy(elbow).addScaledVector(dir,.143);
    }
    for(let i=0;i<count;i++){
      const v=rig[i],{x,y,z,side,arm,base,pec,delt,tri,ao}=v;
      if(v.cut)continue;
      torso(p,x,y,z);
      if(y<.575 && arm<1){
        const spread=side*.055*smooth(.48,.26,y)*smooth(.003,.042,Math.abs(x));
        q.set(x+spread,surface+.054+z,.5-y);
        r.set(x+spread,y+.003667,.237+z);
        q.lerp(r,smooth(.312,.219,y));
        p.lerp(q,smooth(.575,.442,y));
        // Fit the underside of the hips to the fixed cushion as the spine pivots.
        const seat=surface+.008;
        if(p.z>0 && p.y>seat){
          const contact=smooth(0,.021,p.z)*smooth(.14,.08,p.z)*smooth(.055,.013,p.y-seat);
          p.y-=contact*(p.y-seat)*.94;
        }
      }
      if(arm>0) {
        const bone=arms[+(x>0)];
        q.set(x-side*.11,z-.012,.777-y).applyQuaternion(bone.upper).add(bone.shoulder);
        r.set(x-side*.149,z-.022,(.62-y)*1.07).applyQuaternion(bone.lower).add(bone.elbow);
        q.lerp(r,v.elbow);
        p.lerp(q,arm);
      }
      p.toArray(pos,i*3);
      tint.copy(base).lerp(primary,pec*(.72+.28*lift))
        .lerp(secondary,Math.max(delt*(.74+s*.16+lift*.1),tri*(.62+.38*lift)))
        .multiplyScalar(ao).toArray(colors,i*3);
    }
    geometry.attributes.position.needsUpdate=geometry.attributes.color.needsUpdate=true;
    geometry.computeVertexNormals();
  }
  let yaw=.79, elevation=.56;
  function render() {
    const w=canvas.clientWidth,h=canvas.clientHeight;
    if(canvas.width!==Math.floor(w*renderer.getPixelRatio())||canvas.height!==Math.floor(h*renderer.getPixelRatio()))
      renderer.setSize(w,h,false);
    const size=Math.max(1.11,1.15*h/w);
    camera.top=size/2; camera.bottom=-size/2;
    camera.right=size*w/h/2;camera.left=-camera.right;
    camera.updateProjectionMatrix();
    const target=new V(0,centerY,-.061);
    camera.position.set(Math.sin(yaw)*Math.cos(elevation),Math.sin(elevation),Math.cos(yaw)*Math.cos(elevation)).multiplyScalar(2).add(target);
    camera.lookAt(target);
    renderer.render(scene,camera);
  }
  let pointer;
  canvas.onpointerdown=e=>{
    canvas.setPointerCapture(e.pointerId);
    pointer=[e.clientX,e.clientY,yaw,elevation];
  };
  canvas.onpointermove=e=>{
    if(!pointer||!canvas.hasPointerCapture(e.pointerId))return;
    yaw=pointer[2]-(e.clientX-pointer[0])*.01;
    elevation=Math.max(.03,Math.min(1.45,pointer[3]+(e.clientY-pointer[1])*.008));
    render();
  };
  canvas.onlostpointercapture=()=>pointer=null;
  return {pose,render,reset(){yaw=.79;elevation=.56;render()}};
}
