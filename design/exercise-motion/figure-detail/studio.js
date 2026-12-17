// A single WebGL context draws both versions. Capture the unmodified scene
// graph at construction, then put Three's renderer back before the next event.
function studioModel(family,gear){
  const Renderer=T.WebGLRenderer;
  let scene,camera,model;
  try{
    T.WebGLRenderer=class {
      setPixelRatio(){} getPixelRatio(){return 1} setSize(){}
      render(s,c){scene=s;camera=c}
    };
    model=createPress({clientWidth:1,clientHeight:1},vertices,indices,family,gear);
    model.pose(0,0);
    model.render(.56,.30,1);
  }finally{T.WebGLRenderer=Renderer}
  const body=scene.children.find(o=>o.geometry?.attributes.position.array===model.pos);
  const source=body.geometry,base=body.material;
  const skin=refine(model,source,family);
  const matte=new T.MeshBasicMaterial({vertexColors:true});
  matte.onBeforeCompile=s=>{
    s.vertexShader='varying vec3 surfaceN;\n'+s.vertexShader.replace('#include <begin_vertex>',
      '#include <begin_vertex>\n surfaceN=normalMatrix*normal;');
    s.fragmentShader='varying vec3 surfaceN;\n'+s.fragmentShader.replace('#include <opaque_fragment>',`
      vec3 n=normalize(surfaceN);
      float key=dot(n,normalize(vec3(-.58,.81,.58)));
      float sky=dot(n,normalize(vec3(.54,.77,-.48)));
      float rim=pow(1.-abs(n.z),3.);
      float v=.55+.36*smoothstep(-.53,.95,key)+.19*max(0.,sky)+.13*rim;
      v+=.065*pow(max(0.,dot(n,normalize(vec3(-.34,.46,.82)))),12.);
      outgoingLight=pow(max(vec3(.001),diffuseColor.rgb*v),vec3(2.2));
      #include <opaque_fragment>`);
  };
  // Preserve the inner pads and shaft contact. Define the folds between
  // phalanges and soften the cuff on the outside of the existing grip.
  const fingers=[];
  for(const arm of model.arms){
    const palm=arm.grip.children.at(-1);
    palm.children.forEach((mesh,id)=>{
      const original=mesh.geometry,detail=original.clone(),p=detail.attributes.position;
      const tone=[];
      for(let i=0;i<p.count;i++){
        const j=Math.floor(i/16),y=p.getY(i),z=p.getZ(i),r=Math.hypot(y,z);
        const crease=id===0?0:Math.exp(-(((j-13)/1.5)**2))+.85*Math.exp(-(((j-24)/1.3)**2));
        const gap=Math.min(1,Math.max(0,(r-.010)/.006));
        const gain=1+gap*(.025-.048*crease);
        if(id===0&&y<-.021){
          const w=Math.exp(-(((y+.030)/.006)**2));
          p.setXYZ(i,p.getX(i)*(1+.08*w),y,z*(1+.32*w));
          tone.push(.985);
          continue;
        }
        p.setXYZ(i,p.getX(i),y*gain,z*gain);
        tone.push(.96-.11*crease-.14*(1-gap));
      }
      detail.computeVertexNormals();
      if(id===0){
        const n=detail.attributes.normal,dir=new T.Vector3(),point=new T.Vector3();
        for(let i=0;i<p.count;i++){
          const amount=Math.max(0,Math.min(1,(-p.getY(i)-.020)/.008));
          dir.set(p.getX(i),0,p.getZ(i)).normalize();
          point.fromBufferAttribute(n,i).lerp(dir,amount).normalize();
          n.setXYZ(i,point.x,point.y,point.z);
        }
      }
      fingers.push({mesh,original,detail,tone});
    });
  }
  let lastMode,lastPhase;
  function pose(t,detail=true,light=true,gold=true,previous=false){
    const mode=[detail,light,gold,previous].join('/');
    if(lastMode===mode&&lastPhase===t)return;
    lastPhase=t;
    // Never let the production theme cache read a preview hand buffer.
    for(const f of fingers)f.mesh.geometry=f.original;
    model.theme(light);
    if(detail)for(const f of fingers)f.mesh.geometry=f.detail;
    model.pose(0,t);
    if(detail)skin.pose(t,previous);
    else if(!gold){
      const attr=source.attributes.color;
      model.rig.forEach((v,i)=>{
        const scale=v.ao*(light?1.11:.84);
        attr.setXYZ(i,v.base.r*scale,v.base.g*scale,v.base.b*scale);
      });
    }
    if(lastMode!==mode){
      lastMode=mode;
      body.geometry=detail?skin.geo:source;
      body.material=detail?matte:base;
      skin.tint(light,gold,previous);
      for(const f of fingers){
        f.mesh.material=body.material;
        f.mesh.geometry=detail?f.detail:f.original;
        const color=f.detail.attributes.color;
        f.tone.forEach((tone,i)=>{
          const v=tone*(light?.895:.54);
          color.setXYZ(i,v,v*1.006,v*1.02);
        });
        color.needsUpdate=true;
      }
      // theme() recolors whichever geometry was visible before switching.
      if(!detail){
        model.theme(!light);
        // Never let the production theme cache read a preview hand buffer.
    for(const f of fingers)f.mesh.geometry=f.original;
    model.theme(light);
    if(detail)for(const f of fingers)f.mesh.geometry=f.detail;
      }
    }
    scene.updateMatrixWorld(true);
  }
  const V=T.Vector3,press=family==='press',curl=family==='curl';
  function frame(view,yaw,pitch,zoom,aspect){
    const arm=model.arms[1];
    const focus=new V(0,press?.32:curl?.50:.38,press?-.06:curl?.05:.055);
    let height=press?1.19:curl?1.10:1.04;
    if(view===1){
      if(curl)focus.lerpVectors(arm.shoulder,arm.elbow,.5);
      else if(press)focus.set(0,.345,-.248);
      else focus.set(0,.545,.115);
      height=curl?.36:press?.55:.50;
    }else if(view===2){
      focus.lerpVectors(arm.grip.position,arm.elbow,.13);
      height=curl?.195:.26;
    }
    const size=height*Math.max(1,1/aspect)/zoom;
    camera.top=size/2;camera.bottom=-camera.top;
    camera.right=size*aspect/2;camera.left=-camera.right;
    camera.position.set(Math.sin(yaw)*Math.cos(pitch),Math.sin(pitch),Math.cos(yaw)*Math.cos(pitch))
      .multiplyScalar(2).add(focus);
    camera.lookAt(focus);
    camera.updateProjectionMatrix();
    camera.updateMatrixWorld(true);
  }
  return {scene,camera,model,skin,source,pose,frame,fingers,body};
}
