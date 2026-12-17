// Coordinates in body heights. +Y up, +Z toward feet, X across bench.
function createPress(canvas,vertices,indices,family='press',equipment='db') {
  const bench=family==='press',pull=family==='pull',curl=family==='curl';
  const overhead=family==='overhead',seated=overhead&&equipment==='db';
  const hang=family==='hang';
  const sweep=hang||overhead||curl||family==='row'||bench||pull||(family==='squat'&&equipment==='bar');
  const motion=createMotionRig(family,equipment);
  const V = T.Vector3, pi = Math.PI;
  const scene = new T.Scene(), camera = new T.OrthographicCamera(-1,1,1,-1,.01,10);
  const renderer = new T.WebGLRenderer({canvas,antialias:true,alpha:true,preserveDrawingBuffer:false});
  renderer.setPixelRatio(Math.min(devicePixelRatio,1.6));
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
  let strut;
  if(bench){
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
    strut=box(scene,steel,0,0,0,.029,1,.029);
    for(const z of [-.41,.142]) {
      box(scene,steel,0,.021,z,.314,.033,.04);
      for(const s of [-1,1]) box(scene,rubber,s*.143,.021,z,.043,.042,.05);
    }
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
  const bar=new T.Group();
  const place=createEquipment({scene,bar,box,axle,steel,rubber,leather,trim},equipment,family);
  contact(0,0,.78,bench?1.34:.56);
  if(bench)for(const z of [-.41,.142]) contact(0,z,.51,.144);
  const arms=[-1,1].map(side=>{
    if(!hang)contact(side*(bench?.135:.104),bench?.275:pull||seated?.139:.055,.16,.29);
    const grip=new T.Group();
    scene.add(grip);
    if(equipment==="db"){
      axle(grip,steel,0,0,0,.009,.158);
      for(const s of [-1,1]) {
        axle(grip,rubber,s*.065,0,0,.056,.048);
        axle(grip,leather,s*.066,0,0,.057,.007);
        axle(grip,steel,s*.089,0,0,.042,.003);
        axle(grip,rubber,s*.091,0,0,.037,.003);
        axle(grip,trim,s*.093,0,0,.012,.004);
      }
      if(curl||family==="raise")for(const part of grip.children){part.position.x*=.79;part.scale.set(.75,.79,.75);}
    }
    // Rotate only the palm for an underhand curl, leaving the wrist seam
    // and the implement in their original frame. This puts thumbs lateral.
    const palm=new T.Group();
    if(curl)palm.rotation.y=pi;
    grip.add(palm);
    wrapGrip(palm,side,glove,equipment==='free');
    return {side,grip,sweep:sweep?createElbowSweep(hang||overhead||bench||pull||family==='squat'):null,shoulder:new V(),elbow:new V(),upper:new T.Quaternion(),lower:new T.Quaternion()};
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
  // Keep the silhouette neutral; warm highlights follow the working muscles.
  const skin=new T.Color(.82,.82,.84), shorts=new T.Color(.68,.68,.71), shoe=new T.Color(.70,.70,.72);
  const primary=new T.Color(1,.795,.56), secondary=new T.Color(.91,.79,.66);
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
      z+=front*(.003*chest-.003*sternum-.001*lower+.004*abs*(.4+.6*segments));
      z-=front*.008*mound((y-.745)/.068,0);
      shade-=front*(.28*sternum+.21*lower+.10*abs*(1-segments));
    }
    if(!limb){
      // Broaden the ribs gradually above the waist. Preserve the contact
      // patch on the back and leave the feet in the original shoe space.
      x*=1+.042*mound((y-.713)/.061,0)*smooth(.096,.07,u);
      if(y<.53 && y>.075){
        const quad=.105*mound((y-.387)/.069,0);
        const calf=.075*mound((y-.183)/.049,0);
        const gain=(quad+calf)*smooth(.075,.12,y)*smooth(.53,.45,y);
        const mid=.071-.014*smooth(.25,.43,y);
        x+=side*(u-mid)*gain*smooth(.001,.025,u);
        z+=(z-.015)*gain;
      }
    }
    if(limb && y>.51 && y<.79){
      const mid=.149-(y-.62)*.25;
      const bulge=(.24*mound((y-.693)/.052,0)+.235*mound((y-.582)/.039,0))
        *smooth(.51,.55,y)*smooth(.79,.748,y);
      x+=side*(u-mid)*bulge;
      z+=(z-.016)*bulge;
    }
    if(!limb && y>.065 && y<.56)shade*=.88+.12*smooth(.35,.32,y);
    if(!limb && y<.012)shade*=1.45;
    const biceps=arm*smooth(.025,.046,z)*smooth(.633,.67,y)*smooth(.764,.723,y);
    const lat=(1-arm)*smooth(-.005,-.032,z)*smooth(.015,.055,u)*smooth(.592,.666,y)*smooth(.775,.73,y);
    const quad=(1-arm)*smooth(.004,.042,z)*smooth(.28,.331,y)*smooth(.474,.414,y);
    const glute=(1-arm)*smooth(.01,-.025,z)*smooth(.389,.441,y)*smooth(.565,.515,y);
    const main=family==='neutral'?0:bench?pec:curl?biceps:hang||pull||family==='row'?lat:family==='rdl'?glute:overhead||family==='raise'?delt:Math.max(glute,quad);
    return {x,y,z,side,arm,base,pec:main,delt:bench?delt:0,tri:bench?tri:hang||pull?biceps:0,ao:shade*Math.pow(Math.max(.16,raw[7*i+6]/30000),1.18),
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
      float light=.64+.29*key+.18*edge+.13*rim;
      vec3 pigment=diffuseColor.rgb;
      float activeArea=smoothstep(.12,.27,pigment.r-pigment.b);
      vec3 lit=pigment*mix(light,min(1.07,.115+1.13*light),activeArea);
      outgoingLight=pow(max(lit,vec3(.001)),vec3(2.2));
      #include <opaque_fragment>`);
  };
  const body=add(scene,geometry,matte);
  body.frustumCulled=false;
  const p=new V(),q=new V(),r=new V(),tint=new T.Color();
  const legs=createLegRig(surface);
  let centerY;
  let lightMode;
  function theme(light) {
    if(lightMode===light)return;
    lightMode=light;
    rubber.color.setHex(light?0x55555a:0x38383d);
    leather.color.setHex(light?0x76777c:0x424347);
    steel.color.setHex(light?0x909095:0x606166);
    shade.opacity=light ? .26:.62;
    // Hands use the same matte shader and exposure as the forearm.
    for(const {grip} of arms)for(const finger of grip.children[grip.children.length-1].children){
      const color=finger.geometry.attributes.color;
      const bind=finger.userData.bindColor??=color.array.slice();
      for(let k=0;k<bind.length;k++)color.array[k]=bind[k]*(light?1.11:.84);
      color.needsUpdate=true;
    }
  }
  function pose(angle,lift) {
    const a=angle*pi/180, c=Math.cos(a), s=Math.sin(a);
    if(!bench){
      motion.solve(lift);
      centerY=hang?.70:overhead?(seated?.48:.64):family==='row'?.38:.50;
    }else{
      centerY=.30+(equipment==='bar'?.102:.04)*angle/45;
      legs.solve(a);
      pad.rotation.x=a;
      const anchor=new V(0,-.068,-.354).applyAxisAngle(new V(1,0,0),a).add(pad.position);
      const foot=new V(0,.054,-.407);
      strut.position.lerpVectors(anchor,foot,.5);
      strut.scale.y=anchor.distanceTo(foot);
      strut.quaternion.setFromUnitVectors(new V(0,1,0),anchor.sub(foot).normalize());
    }
    function torso(v,x,y,z) {
      return v.set(x,surface+(z+.054)*c+(y-.5)*s,(.5-y)*c+(z+.054)*s);
    }
    for(const bone of arms) {
      if(bench)torso(bone.shoulder,.11*bone.side,.777,.012);
      if(bench && equipment==='db')pressRig.solve(angle,lift,bone);
      else motion.arm(bone,lift,angle);
      if(sweep)bone.sweep.fit(bone);
    }
    const cable=place(arms,motion);
    for(let i=0;i<count;i++){
      const v=rig[i],{x,y,z,side,arm,base,pec,delt,tri,ao}=v;
      if(v.cut)continue;
      if(bench){
        torso(p,x,y,z);
        if(y<.63 && arm<1)legs.skin(p,x,y,z);
      }else motion.skin(p,x,y,z,side);
      if(arm>0) {
        const bone=arms[+(x>0)];
        q.set(x-side*.11,z-.012,.777-y).applyQuaternion(bone.upper).add(bone.shoulder);
        // Extend along the bone axis, not uniformly across the joint.
        const reach=(maleFit.upper-Math.hypot(.039,.01,.157))/maleFit.upper;
        const stretch=reach*Math.min(1,Math.max(0,(.777-y)/.157));
        q.addScaledVector(bone.elbow,stretch).addScaledVector(bone.shoulder,-stretch);
        const distal=(.62-y)*(maleFit.fore-.022)/.116;
        r.set(x-side*.149,z-.022,distal).applyQuaternion(bone.lower).add(bone.elbow);
        q.lerp(r,v.elbow);
        if(sweep)bone.sweep.deform(q,bone,x,y,z);
        // Tuck the irregular cut ring into the palm, matching the lifted wrist axis.
        if(y<.543){
          const depth=smooth(.528,.505,y);
          const dx=(x-side*(.171-.007*depth))*.95;
          const dz=(.029+.003*depth-z)*.91;
          // Keep the open mesh edge inside the heel of the sculpted palm.
          const taper=Math.min(1,(.019-.013*depth)/Math.hypot(dx,dz));
          // Preserve the forearm cross section through pronation. Mixing
          // vertices with opposing roll angles used to pinch the wrist.
          const along=distal-maleFit.fore;
          if(hang||overhead||family==='raise'){
            r.set(dx*taper,-dz*taper,0).applyQuaternion(bone.lower)
              .addScaledVector(bone.elbow,-along/maleFit.fore)
              .addScaledVector(bone.grip.position,1+along/maleFit.fore);
          }else{
            r.set(dx*taper,along,dz*taper)
              .applyQuaternion(bone.grip.quaternion).add(bone.grip.position);
          }
          q.lerp(r,smooth(.543,.515,y));
        }
        p.lerp(q,arm);
      }
      p.toArray(pos,i*3);
      tint.copy(base).multiplyScalar(lightMode?1.11:.84).lerp(primary,pec*(.69+.31*lift))
        .lerp(secondary,Math.max(delt*(.23+s*.05+lift*.10),tri*(.18+.09*lift)))
        .multiplyScalar(ao).toArray(colors,i*3);
    }
    relax();
    geometry.attributes.position.needsUpdate=geometry.attributes.color.needsUpdate=true;
    geometry.computeVertexNormals();
    return cable;
  }
  function render(yaw,elevation,zoom) {
    const w=canvas.clientWidth,h=canvas.clientHeight;
    if(canvas.width!==Math.floor(w*renderer.getPixelRatio())||canvas.height!==Math.floor(h*renderer.getPixelRatio()))
      renderer.setSize(w,h,false);
    // Allow for the far plate at lockout, including oblique views.
    const wide=bench && equipment==='bar';
    const size=Math.max(hang?1.51:overhead?(seated?1.16:1.49):wide?1.24:bench?1.09:1.145,1.15*h/w)/zoom;
    camera.top=size/2; camera.bottom=-size/2;
    camera.right=size*w/h/2;camera.left=-camera.right;
    camera.updateProjectionMatrix();
    const target=new V(0,centerY,bench?-.061:seated?-.045:pull?.035:0);
    camera.position.set(Math.sin(yaw)*Math.cos(elevation),Math.sin(elevation),Math.cos(yaw)*Math.cos(elevation)).multiplyScalar(2).add(target);
    camera.lookAt(target);
    renderer.render(scene,camera);
  }
  function dispose() {
    scene.traverse(object=>{
      if(object.geometry)object.geometry.dispose();
      if(object.material)object.material.dispose();
    });
    shade.map.dispose();
    renderer.dispose();
    renderer.forceContextLoss();
  }
  return {pose,render,dispose,theme,arms,motion,pos,rig,bar};
}
