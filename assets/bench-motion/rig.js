// Shared landmarks in body heights. The skin in scene.js uses the press bind
// frame (+Z down the body); pitch it upright before applying standing rotations.
const maleFit={upper:.162,fore:.143,hip:.47,knee:.264,ankle:.064,sole:-110/30000};
// Half of the EZ bar. Its sloped straight section is centred on the hand.
const ezGrip={x:.147,half:.052,yaw:.37};
function createMotionRig(family,equipment,fit=maleFit) {
  const V=T.Vector3,Q=T.Quaternion,pi=Math.PI;
  const {upper,fore,hip,knee,ankle}=fit;
  const bench=family==='press',pull=family==='pull',squat=family==='squat';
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
    // Work upwards from the planted ankle. Both leg segment lengths stay fixed.
    const flex=pull?1.54:squat?.08+1.52*t:.035;
    let lean=pull?-.18:squat?.045+.58*t:0;
    const shinAngle=pull?0:squat?.06+.48*t:.035;
    anklePt.set(0,ankle-fit.sole,pull?.09:.012);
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
  }
  function skin(p,x,y,z,side){
    torso(p,x,y,z);
    if(y>.55)return;
    const spread=(squat?.031:.014)*side*smooth(.48,.29,y)*smooth(0,.03,Math.abs(x));
    tmp.set(x+spread,y-hip,z).applyQuaternion(thigh).add(origin);
    aux.set(x+spread,y-knee,z).applyQuaternion(shin).add(kneePt);
    tmp.lerp(aux,smooth(knee+.038,knee-.038,y));
    if(y<.125){
      aux.set(x+spread,y-ankle,z);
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
    if(bench){
      // Lower toward the upper chest in pad space. Lockout remains above
      // the shoulder in gravity space and both wrists share one shaft.
      const a=angle*pi/180,k=angle/45;
      const along=.065-.047*k,normal=.102+.009*k;
      const y=normal*Math.cos(a)-along*Math.sin(a);
      const z=normal*Math.sin(a)+along*Math.cos(a);
      target.set(s*.25,S.y+y*(1-t)+.269*t,S.z+z*(1-t));
    }
    if(pull)target.set(s*.242,.81-.245*t,-.048);
    if(squat) {
      if(equipment==='bar')torso(target,s*.229,.790,-.061);
      else target.set(s*.096,S.y-.014,S.z+.299);
    }
    if(family==='raise'){
      // A small forward sweep and constant soft elbow, with a neutral grip.
      const a=.255+1.31*t,roll=s*(a-pi),flex=.295;
      E.copy(S).add(tmp.set(s*Math.sin(a),-Math.cos(a),.086).setLength(upper));
      g.rotation.set(flex,s*pi/2,roll,'ZXY');
      target.copy(E).add(tmp.set(0,fore,0).applyQuaternion(g.quaternion));
    }else if(family==='curl'){
      const a=.54+1.87*t;
      const lateral=equipment==='ez'?ezGrip.x-.11:.037;
      E.copy(S).add(tmp.set(s*lateral,-Math.sqrt(upper*upper-lateral*lateral-.024*.024),.024));
      target.copy(E).add(tmp.set(0,-Math.cos(a),Math.sin(a)).multiplyScalar(fore));
    } else {
      const d=tmp.subVectors(target,S),len=d.length();
      d.normalize();
      const along=(upper*upper-fore*fore+len*len)/(2*len);
      if(bench)bend.set(s,-.7,.45);
      else if(pull)bend.set(s,-1,-.22);
      else bend.set(s*.35,-1,-.65);
      bend.addScaledVector(d,-bend.dot(d)).normalize();
      E.copy(S).addScaledVector(d,along).addScaledVector(bend,Math.sqrt(Math.max(0,upper*upper-along*along)));
    }
    g.position.copy(target);
    const u=tmp.subVectors(E,S).normalize(),v=aux.subVectors(target,E).normalize();
    if(bench){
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
