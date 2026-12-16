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
  const steel=mat(0x56595c,.55), rubber=mat(0x24262b), leather=mat(0x323337);
  const trim=mat(0xbca06b,.38), glove=new T.MeshBasicMaterial({vertexColors:true});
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
    wrapGrip(grip,side,glove);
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
  // Surface colors in display space, matching the Home orbit material.
  const skin=new T.Color(.48,.474,.458), shorts=new T.Color(.336,.336,.344), shoe=new T.Color(.32,.317,.312);
  const primary=new T.Color(1,.866,.643), secondary=new T.Color(.855,.59,.268);
  const sq=x=>x*x;
  function rounded(a,b,r) {
    return Math.min(a,b)-.25*r*sq(Math.max(0,1-Math.abs(a-b)/r));
  }
  const mound=(x,y)=>Math.exp(-x*x-y*y);
  const rig=Array.from({length:count},(_,i)=>{
    let x=raw[7*i]/30000,y=raw[7*i+1]/30000,z=raw[7*i+2]/30000;
    const u=Math.abs(x), side=Math.sign(x);
    const limb=u>.096+.022*(1-smooth(.51,.68,y)) && y>.39;
    const armWeight=smooth(.071,.118,u)*smooth(.85,.805,y);
    const arm=+limb+(armWeight-(+limb))*smooth(.699,.739,y);
    const base=skin.clone();
    if(!limb) {
      base.lerp(shorts,smooth(.353,.366,y)*smooth(.564,.554,y));
      base.lerp(shoe,smooth(.066,.059,y));
    }
    const seam=.755-.46*(u-.103)-.18*Math.abs(z-.01);
    const edge=rounded(Math.min(y-.716-6.8*sq(u-.054),.794-1.9*sq(u-.031)-y),
      Math.min(u-.001,.095-10*sq(y-.747)-u),.02);
    const pec=smooth(-.002,.005,Math.min(z-.025,edge));
    const delt=Math.max(arm*smooth(.732,.756,y)*smooth(.85,.817,y),smooth(-.002,.006,rounded(Math.min(y-seam,.826-9*sq(u-.097)-y),
      u-.077-.31*(.806-y),.018)));
    const axis=u-.128+.29*(y-.7);
    const tri=arm*smooth(-.003,.003,rounded(Math.min(y-.646-15*sq(axis),seam-.001-y),
      Math.min(.011+.15*(u-.132)-z,.031-Math.abs(axis)-3.2*sq(y-.703)),.014));
    // Shallow sculpt in bind space, preserving joint centers and the back contact patch.
    let shade=1;
    if(!limb && z>.018 && y>.565 && y<.823) {
      const chest=mound((u-.044)/.041,(y-.755)/.032);
      const sternum=mound(u/.007,(y-.752)/.044);
      const lower=mound((u-.045)/.05,(y-.718-4*sq(u-.052))/.005);
      const abs=mound((u-.023)/.021,(y-.646)/.067);
      const segments=.5+.5*Math.cos(185*(y-.686));
      const front=smooth(.025,.062,z);
      z+=front*(.009*chest-.004*sternum-.002*lower+.004*abs*(.4+.6*segments));
      shade-=front*(.28*sternum+.21*lower+.10*abs*(1-segments));
    }
    if(limb && y>.52 && y<.76){
      const mid=.149-(y-.62)*.25;
      const bulge=.13*mound((y-.695)/.048,0)+.085*mound((y-.581)/.027,0);
      x+=side*(u-mid)*bulge;
      z+=(z-.016)*bulge;
    }
    if(!limb && y>.065 && y<.56)shade*=.88+.12*smooth(.35,.32,y);
    if(!limb && y<.012)shade*=1.45;
    return {x,y,z,side,arm,base,pec,delt,tri,ao:shade*Math.pow(Math.max(.16,raw[7*i+6]/30000),1.18),
      elbow:smooth(.652,.585,y),cut:limb && y<.504};
  });
  const keep=[];
  for(let k=0;k<faces.length;k+=3){
    const a=faces[k],b=faces[k+1],c=faces[k+2];
    if(!rig[a].cut&&!rig[b].cut&&!rig[c].cut) keep.push(a,b,c);
  }
  geometry.setIndex(keep);
  // Relax only the transition between bone weights, not the whole mesh.
  const neighbors=Array.from({length:count},()=>new Set());
  for(let i=0;i<keep.length;i+=3) {
    for(let j=0;j<3;j++){
      const a=keep[i+j], b=keep[i+(j+1)%3];
      neighbors[a].add(b); neighbors[b].add(a);
    }
  }
  const joints=[];
  rig.forEach(({arm,elbow,x,y},i)=>{
    if(neighbors[i].size && ((Math.abs(x)>.065 && y>.70 && y<.83) ||
      (arm>0 && elbow>0 && elbow<1)))joints.push([3*i,Array.from(neighbors[i],n=>3*n)]);
  });
  const temp=new Float32Array(pos.length);
  function relax() {
    for(let pass=0;pass<3;pass++) {
      temp.set(pos);
      for(const [idx,ns] of joints)for(let k=0;k<3;k++){
        let sum=0;
        for(const j of ns)sum+=temp[j+k];
        pos[idx+k]+=(sum/ns.length-temp[idx+k])*.48;
      }
    }
  }
  const matte=glove;
  matte.onBeforeCompile=shader=>{
    shader.vertexShader='varying vec3 eyeNormal;\n'+shader.vertexShader.replace('#include <begin_vertex>',
      '#include <begin_vertex>\n eyeNormal = normalMatrix * normal;');
    shader.fragmentShader='varying vec3 eyeNormal;\n'+shader.fragmentShader.replace('#include <opaque_fragment>',`
      vec3 N=normalize(eyeNormal);
      float key=max(0.,dot(N,normalize(vec3(-.36,.92,.38))));
      float edge=max(0.,dot(N,normalize(vec3(.62,.73,-.42))));
      float rim=pow(max(0.,1.-abs(N.z)),2.4);
      float light=.38+.34*key+.43*edge+.60*rim;
      vec3 pigment=diffuseColor.rgb;
      float activeArea=smoothstep(.12,.27,pigment.r-pigment.b);
      vec3 lit=pigment*mix(light,min(1.07,.115+1.13*light),activeArea);
      outgoingLight=pow(max(lit,vec3(.001)),vec3(2.2));
      #include <opaque_fragment>`);
  };
  const body=add(scene,geometry,matte);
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
      grip.rotation.z=side*.06*lift;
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
        // Tuck the irregular cut ring into the palm, matching the lifted wrist axis.
        if(y<.543){
          const taper=1-.42*smooth(.527,.512,y);
          r.set((x-side*.171)*.91*taper,(.62-y)*1.07-.143,(.026-z)*.84*taper)
            .applyQuaternion(bone.grip.quaternion).add(bone.grip.position);
          q.lerp(r,smooth(.543,.515,y));
        }
        p.lerp(q,arm);
      }
      p.toArray(pos,i*3);
      tint.copy(base).lerp(primary,pec*(.69+.31*lift))
        .lerp(secondary,Math.max(delt*(.67+s*.12+lift*.21),tri*(.62+.36*lift)))
        .multiplyScalar(ao).toArray(colors,i*3);
    }
    relax();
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
