// Shared landmarks in body heights. The skin in scene.js uses the press bind
// frame (+Z down the body); pitch it upright before applying standing rotations.
const maleFit={upper:.171,fore:.178,hip:.488,knee:.260,ankle:.047,sole:-110/30000};
const hangFit={height:1.204,travel:.278,half:.242,hipY:.585,hipZ:-.081};
const pullFit={start:.846,travel:.257,line:-.082,pad:.3685,seat:.217};
// Half of the EZ bar. Its sloped straight section is centred on the hand.
const ezGrip={x:.147,half:.052,yaw:.37};
function createMotionRig(family,equipment,fit=maleFit) {
  const V=T.Vector3,Q=T.Quaternion,pi=Math.PI;
  const {upper,fore,hip,knee,ankle}=fit;
  const bench=family==='press',pull=family==='pull',squat=family==='squat';
  const row=family==='row',hinge=row||family==='rdl';
  const overhead=family==='overhead',seated=overhead&&equipment==='db';
  const hang=family==='hang',assisted=equipment==='assisted';
  const sitting=pull||seated;
  let tuck=0;
  const origin=new V(),shin=new Q(),thigh=new Q(),spine=new Q();
  const anklePt=new V(),kneePt=new V(),axis=new V(1,0,0);
  const vertical=new V(0,1,0);
  const bind=new Q().setFromAxisAngle(axis,pi/2);
  const tmp=new V(),aux=new V(),target=new V(),bend=new V();
  const smooth=(a,b,v)=>{
    const t=Math.min(1,Math.max(0,(v-a)/(b-a)));
    return t*t*(3-2*t);
  };
  function torso(p,x,y,z){
    return p.set(x,y-hip,z).applyQuaternion(spine).add(origin);
  }
  function solve(t){
    if(hang){
      // Translate the entire lower chain from the pelvis. No leg drive.
      origin.set(0,hangFit.hipY+hangFit.travel*t,hangFit.hipZ);
      spine.setFromAxisAngle(axis,-.11);
      thigh.setFromAxisAngle(axis,-.08);
      shin.setFromAxisAngle(axis,assisted?1.44:.16);
      kneePt.set(0,knee-hip,0).applyQuaternion(thigh).add(origin);
      anklePt.set(0,ankle-knee,0).applyQuaternion(shin).add(kneePt);
      return;
    }
    // Work upwards from the planted ankle. Both leg segment lengths stay fixed.
    const fold=row?1:t;
    const flex=hinge?.035+(row?.435:.35)*fold:sitting?1.54:squat?.08+1.52*t:.035;
    let lean=hinge?(row?1.12:1.30*t):pull?-.18:squat?.045+.58*t:0;
    const shinAngle=hinge?(row?.06:.035-.08*t):sitting?0:squat?.06+.48*t:.035;
    anklePt.set(0,ankle-fit.sole,sitting?.09:.012);
    shin.setFromAxisAngle(axis,shinAngle);
    thigh.setFromAxisAngle(axis,-flex);
    kneePt.set(0,knee-ankle,0).applyQuaternion(shin).add(anklePt);
    origin.set(0,hip-knee,0).applyQuaternion(thigh).add(kneePt);
    // Keep the high-bar path above the planted foot, including mid descent.
    if(squat && equipment==='bar'){
      const back=.790-hip;
      lean=Math.atan2(.061,back)+Math.asin((.008+.019*t-origin.z)/Math.hypot(back,.061));
    }
    spine.setFromAxisAngle(axis,lean);
    if(overhead&&!seated)tuck=(.010+.019*smooth(0,.19,t))*(1-smooth(.54,.84,t));
  }
  function skin(p,x,y,z,side){
    torso(p,x,y,z);
    if(tuck)p.z-=tuck*smooth(.79,.884,y);
    if(y>.55)return;
    const spread=(squat?.031:.014)*side*smooth(.48,.29,y)*smooth(0,.03,Math.abs(x));
    tmp.set(x+spread,y-hip,z).applyQuaternion(thigh).add(origin);
    aux.set(x+spread,y-knee,z).applyQuaternion(shin).add(kneePt);
    tmp.lerp(aux,smooth(knee+.038,knee-.038,y));
    if(y<.125){
      aux.set(x+spread,y-ankle,z);
      if(hang)aux.applyQuaternion(shin);
      if(squat)aux.applyAxisAngle(vertical,side*.18);
      tmp.lerp(aux.add(anklePt),smooth(.125,.074,y));
    }
    p.lerp(tmp,smooth(.55,.395,y));
  }
  // Sphere intersection with an explicit bend pole. Only the hand frame rolls
  // about the shaft, so a rigid bar never follows the left/right elbow splay.
  function arm(b,t,angle){
    const {side:s,shoulder:S,elbow:E,grip:g}=b;
    if(!bench)torso(S,s*.11,.777,.012);
    if(family==='raise'){
      // A modest scapular rise and protraction, without swinging the trunk.
      S.y+=.012*t*t;
      S.z+=.009*t;
      S.x-=s*.004*t;
    }
    if(bench){
      // Lower toward the upper chest in pad space. Lockout remains above
      // the shoulder in gravity space and both wrists share one shaft.
      const a=angle*pi/180,k=angle/45;
      const along=.065-.047*k,normal=.102+.009*k;
      const y=normal*Math.cos(a)-along*Math.sin(a);
      const z=normal*Math.sin(a)+along*Math.cos(a);
      target.set(s*.25,S.y+y*(1-t)+Math.sqrt((upper+fore-.002)**2-.14**2)*t,S.z+z*(1-t));
    }
    if(hinge){
      // Follow the shin and thigh with long arms. For rows keep the hip
      // fixed and retract the shoulder as the shaft approaches the ribs.
      if(row){
        torso(S,s*(.11+.006*t),.777,.026-.033*t);
        torso(target,s*.168,.683,.093);
        const drop=Math.sqrt((upper+fore-.001)**2-(target.x-S.x)**2);
        target.lerp(tmp.set(target.x,S.y-drop,S.z),1-t);
      }else{
        target.set(s*.148,0,.102-.05*t-.004*Math.sin(Math.PI*t)**4);
        target.y=S.y-Math.sqrt((upper+fore-.0005)**2-(target.x-S.x)**2-(target.z-S.z)**2);
      }
    }
    if(hang){
      const rise=1-smooth(0,1,t);
      S.y+=.048*Math.sin(.62*rise);
      S.x-=s*.048*(1-Math.cos(.62*rise));
      S.z+=.006*rise;
      target.set(s*hangFit.half,hangFit.height,0);
    }
    if(pull)target.set(s*.242,pullFit.start-pullFit.travel*t,pullFit.line);
    if(squat) {
      if(equipment==='bar')torso(target,s*.229,.790,-.061);
      else target.set(s*.096,S.y-.018,S.z+upper+fore-.008);
    }
    if(family==='raise'){
      // A small forward sweep and gradual elbow flexion, with a neutral grip.
      const a=.265+1.335*t,roll=s*(a-pi-.14-.27*t),flex=.53;
      E.copy(S).add(tmp.set(s*Math.sin(a),-Math.cos(a),.115).setLength(upper));
      g.rotation.set(flex,s*pi/2,roll,'ZXY');
      target.copy(E).add(tmp.set(0,fore,0).applyQuaternion(g.quaternion));
    }else if(overhead){
      // Elevate the shoulder girdle and guide the upper arm in the scapular
      // plane. Solve the vertical wrist component from the fixed forearm.
      const rise=smooth(.03,1,t);
      // Rotate the lateral shoulder landmark about the clavicular base.
      const rotation=.62*rise;
      S.y+=.048*Math.sin(rotation);
      S.x-=s*.048*(1-Math.cos(rotation));
      S.z+=.006*rise;
      const a=(seated?-.61:-.68)+(seated?1.96:1.88)*t;
      const plane=(seated?.37:.74)*(1-.87*rise);
      E.copy(S).add(tmp.set(s*Math.cos(plane)*Math.cos(a),Math.sin(a),
        Math.sin(plane)*Math.cos(a)).multiplyScalar(upper));
      const x=s*(seated?.245-.111*rise:.209);
      const z=seated?origin.z+.062-.045*rise:.098-.086*smooth(.52,.91,t);
      target.set(x,E.y+Math.sqrt(fore**2-(x-E.x)**2-(z-E.z)**2),z);
    }else if(family==='curl'){
      const start=equipment==="db"?.535:.43;
      const a=start+(2.45-start)*t;
      const forward=.021+.021*t*t*(2-t);
      const lateral=equipment==='ez'?ezGrip.x-.11:.037;
      E.copy(S).add(tmp.set(s*lateral,-Math.sqrt(upper*upper-lateral*lateral-forward*forward),forward));
      target.copy(E).add(tmp.set(0,-Math.cos(a),Math.sin(a)).multiplyScalar(fore));
    } else {
      const d=tmp.subVectors(target,S),len=d.length();
      d.normalize();
      const along=(upper*upper-fore*fore+len*len)/(2*len);
      if(bench)bend.set(s,-.7,.45);
      else if(hinge)bend.set(s*.32,.2,-1);
      else if(hang)bend.set(s,-1,.20);
      else if(pull)bend.set(s,-1,-.22);
      else bend.set(s*.35,-1,-.65);
      bend.addScaledVector(d,-bend.dot(d)).normalize();
      E.copy(S).addScaledVector(d,along).addScaledVector(bend,Math.sqrt(Math.max(0,upper*upper-along*along)));
    }
    g.position.copy(target);
    const u=tmp.subVectors(E,S).normalize(),v=aux.subVectors(target,E).normalize();
    if(overhead||hang){
      // Going from bind-down to overhead crosses the antipode. Carry one
      // frame from the shoulder down the chain instead of rolling each
      // bone independently through a half-turn at lockout.
      b.upper.setFromUnitVectors(bend.set(s*.039,-.157,.01).normalize(),u).multiply(bind);
      b.lower.setFromUnitVectors(u,v).multiply(b.upper);
    }else if(bench){
      b.upper.setFromUnitVectors(bend.set(s*.039,.01,.157).normalize(),u);
      b.lower.setFromUnitVectors(bend.set(s*.022,.006,.11).normalize(),v);
    } else {
      b.upper.setFromUnitVectors(bend.set(s*.039,-.157,.01).normalize(),u).multiply(bind);
      b.lower.setFromUnitVectors(bend.set(s*.022,-.11,.006).normalize(),v).multiply(bind);
    }
    if(family!=='raise')g.quaternion.setFromAxisAngle(axis,Math.atan2(v.z,v.y));
    if(equipment==='ez')g.rotateY(s*ezGrip.yaw);
  }
  return {solve,skin,arm,origin,kneePt,anklePt};
}


// Sweep elbow cross-sections around an arc tangent to both bones. Linear
// blending of the two poses cancels opposing radii in a deep curl.
function createElbowSweep(transport){
  const V=T.Vector3;
  const u=new V(),v=new V(),normal=new V(),across=new V(),middle=new V();
  const point=new V(),radiusVector=new V();
  let angle,trim,radius,elastic,roll=0,twist=0;
  // In presses and overhead grips the bind width is no longer aligned
  // with the hinge. Transport it along the bend before blending roll.
  function rotation(q,end){
    point.set(1,0,0).applyQuaternion(q);
    return Math.atan2(point.dot(end),point.dot(across));
  }
  function fit(b){
    u.subVectors(b.elbow,b.shoulder).normalize();
    v.subVectors(b.grip.position,b.elbow).normalize();
    angle=u.angleTo(v);
    normal.copy(v).addScaledVector(u,-u.dot(v)).normalize();
    across.crossVectors(normal,u).normalize();
    middle.subVectors(v,u).normalize();
    if(transport){
      roll=rotation(b.upper,normal);
      radiusVector.copy(normal).multiplyScalar(Math.cos(angle)).addScaledVector(u,-Math.sin(angle));
      const delta=rotation(b.lower,radiusVector)-roll;
      twist=Math.atan2(Math.sin(delta),Math.cos(delta));
    }
    elastic=Math.sin(angle/2)**2;
    trim=.032+.028*elastic;
    radius=trim/Math.tan(angle/2);
  }
  function deform(out,b,x,y,z){
    const offset=.62-y;
    const d=offset*(offset<0?maleFit.upper/.157:(maleFit.fore-.022)/.116);
    const fade=Math.min(1,Math.max(0,(Math.abs(d)-trim)/.043));
    if(fade===1)return;
    const s=Math.max(-1,Math.min(1,d/trim));
    const eased=s-.22*elastic*s*(1-s*s);
    const a=(eased+1)*.5*angle,sa=Math.sin(a),ca=Math.cos(a);
    const dz=z-(.022+.067*offset),dx=x-b.side*(.149+.29*offset);
    const phi=roll+twist*(s+1)*.5;
    const width=dx*Math.cos(phi)-dz*Math.sin(phi);
    const depth=dz*Math.cos(phi)+dx*Math.sin(phi);
    radiusVector.copy(normal).multiplyScalar(ca).addScaledVector(u,-sa);
    point.copy(b.elbow).addScaledVector(u,-trim+radius*sa)
      .addScaledVector(normal,radius*(1-ca))
      .addScaledVector(u,Math.min(0,d+trim))
      .addScaledVector(v,Math.max(0,d-trim))
      .addScaledVector(across,width*(1+.08*elastic))
      .addScaledVector(radiusVector,depth);
    // Preserve a rounded olecranon outside the bend. Move the inside less,
    // giving the soft tissue a compressed but non-inverted elbow crease.
    const back=Math.max(0,Math.min(1,.5-depth/.047));
    point.addScaledVector(middle,-elastic*(.011+.014*back)*(1-s*s)**2);
    out.lerp(point,1-fade*fade*(3-2*fade));
  }
  return {fit,deform};
}
