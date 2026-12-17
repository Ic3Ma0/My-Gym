// The old flat pose defines segment lengths. Y is vertical, +Z points to the feet.
// Solve one side in positive X, then mirror the deformation around the midline.
function createLegRig(surface) {
  const V=T.Vector3, Q=T.Quaternion;
  const hip0=new V(.055,surface+.054,.03);
  const knee0=new V(.124,.267,.237);
  const ankle=new V(.138,.064,.244);
  const femur=knee0.clone().sub(hip0), tibia=knee0.clone().sub(ankle);
  const hip=hip0.clone(),knee=knee0.clone(),thigh=new Q(),shin=new Q();
  const direction=new V(),q=new V(),r=new V(),center=new V();
  const upperAxis=femur.clone().normalize(), lowerAxis=tibia.clone().normalize();
  let tilt,angle;
  const smooth=(lo,hi,x)=>{
    const t=Math.min(1,Math.max(0,(x-lo)/(hi-lo)));
    return t*t*(3-2*t);
  };
  function solve(a) {
    if(angle===a)return;
    angle=a;
    tilt=.34*a;
    // Roll the pelvis forward along the seat as the back support rises.
    hip.z=hip0.z+.048*Math.sin(a);
    hip.y=hip0.y-.009-.008*Math.sin(a);
    knee.x=knee0.x+.009*Math.sin(a);
    // Intersect the two bone spheres in the knee plane, selecting the forward knee.
    const upperSq=femur.lengthSq()-(knee.x-hip.x)**2;
    const lowerSq=tibia.lengthSq()-(knee.x-ankle.x)**2;
    const dy=ankle.y-hip.y,dz=ankle.z-hip.z,d=Math.hypot(dy,dz);
    const along=(upperSq-lowerSq+d*d)/(2*d);
    const out=Math.sqrt(upperSq-along*along);
    knee.y=hip.y+(along*dy+out*dz)/d;
    knee.z=hip.z+(along*dz-out*dy)/d;
    thigh.setFromUnitVectors(upperAxis,direction.subVectors(knee,hip).normalize());
    shin.setFromUnitVectors(lowerAxis,direction.subVectors(knee,ankle).normalize());
  }
  const curve=(v0,v1,m0,m1,t)=>v0+(v1-v0)*t*t*(3-2*t)+t*(1-t)*((1-t)*m0-t*m1);
  function skin(p,x,y,z) {
    const u=Math.abs(x);
    // Ease the sharp ridge of the standing quadriceps into the seated hip crease.
    z-=.007*smooth(.034,.07,z)*Math.exp(-(((y-.415)/.032)**2));
    const spread=.055*smooth(.47,.26,y)*smooth(.003,.042,u);
    q.set(u+spread,surface+.054+z,.5-y).sub(hip0).applyQuaternion(thigh).add(hip);
    if(y>.312){
      // Arc through the waist and pelvis with shared tangents at the hip.
      // Turn the entire cross-section around its center instead of blending
      // opposing skin points, which used to compress the front of the shorts.
      const a=angle, ct=Math.cos(tilt),st=Math.sin(tilt);
      if(y>=.47){
        const t=(y-.47)/.16,c=Math.cos(a),s=Math.sin(a);
        const pitch=tilt+(a-tilt)*t*t*(3-2*t);
        q.y=curve(hip.y,surface+.054*c+.13*s,.16*st,.16*s,t)+z*Math.cos(pitch);
        q.z=curve(hip.z,.054*s-.13*c,-.16*ct,-.16*c,t)+z*Math.sin(pitch);
        q.x=u;
      } else {
        const span=.158, t=(.47-y)/span;
        center.set(u+spread,surface+.054,.03+span).sub(hip0).applyQuaternion(thigh).add(hip);
        direction.set(0,0,span).applyQuaternion(thigh);
        const cy=curve(hip.y,center.y,-span*st,direction.y,t);
        const cz=curve(hip.z,center.z,span*ct,direction.z,t);
        r.set(0,z,0).applyQuaternion(thigh);
        direction.set(0,z*ct,z*st).lerp(r,t*t*(3-2*t));
        q.y=cy+direction.y;
        q.z=cz+direction.z;
        q.x=u+spread+(q.x-u-spread)*t*t*(3-2*t);
      }
    }
    if(y<.312) {
      // Flatten the shallow rounding of the exported sole, leaving the toe box intact.
      const height=Math.max(0,y)+.003667*smooth(0,.014,y);
      r.set(u+spread,height,.237+z);
      center.copy(r).sub(ankle).applyQuaternion(shin).add(ankle);
      r.lerp(center,smooth(.068,.122,y));
      q.lerp(r,smooth(.312,.219,y));
    }
    // Maintain the volume of the seated glutes and compress soft tissue
    // against the two support planes. The transition follows the cushion edge.
    const glute=smooth(.57,.485,y)*smooth(.33,.46,y)*smooth(.036,-.014,z);
    q.y-=glute*.011;
    if(y>.29) {
      const seat=surface+.008;
      const contact=smooth(-.019,.002,q.z)*smooth(.18,.144,q.z)*smooth(.101,.079,q.x);
      const height=q.y-seat;
      q.y+=contact*(.0004+.5*(height+Math.hypot(height,.003))-height);
      const c=Math.cos(angle),s=Math.sin(angle);
      const h=(q.y-surface)*c+q.z*s;
      const d=(q.y-surface)*s-q.z*c;
      if(d>0 && h<.006){
        const push=smooth(0,.006,d)*smooth(.094,.079,q.x)*(.5*(Math.hypot(h,.001)-h));
        q.y+=push*c;
        q.z+=push*s;
      }
    }
    p.set(Math.sign(x)*q.x,q.y,q.z);
  }
  return {solve,skin,hip,knee,ankle};
}
