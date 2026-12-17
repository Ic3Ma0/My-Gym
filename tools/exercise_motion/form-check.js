// family, implement, minimum elbow depth and area retention, maximum
// surface step, min/max half-grip, minimum shoulder-relative elbow travel.
const limits={
  站姿杠铃推举:['overhead','bar',.032,.65,.024,.209,.209,.22],
  坐姿哑铃推举:['overhead','db',.034,.66,.023,.134,.245,.22],
  平板哑铃卧推:['press','db',.043,.62,.021,.110,.254,.25],
  上斜哑铃卧推:['press','db',.043,.60,.022,.110,.225,.26],
  平板杠铃卧推:['press','bar',.043,.62,.015,.250,.250,.21],
  上斜杠铃卧推:['press','bar',.043,.60,.016,.250,.250,.22],
  哑铃弯举:['curl','db',.036,.63,.006,.147,.147,.009],
  杠铃弯举:['curl','bar',.036,.63,.006,.147,.147,.009],
  曲杆弯举:['curl','ez',.036,.63,.006,.147,.147,.009],
  哑铃侧平举:['raise','db',.041,.68,.016,.174,.418,.18],
  徒手深蹲:['squat','free',.040,.74,.024,.096,.096,0],
  杠铃深蹲:['squat','bar',.030,.70,.023,.229,.229,.03],
  引体向上:['hang','fixed',.032,.70,.016,.242,.242,.20],
  辅助引体向上:['hang','assisted',.032,.70,.016,.242,.242,.20],
  高位下拉:['pull','cable',.032,.60,.016,.242,.242,.20],
  杠铃罗马尼亚硬拉:['rdl','bar',.042,.73,.018,.148,.148,.09],
  杠铃俯身划船:['row','bar',.038,.63,.015,.168,.168,.19],
};
function profile(name,family,gear){
  const p=limits[name];
  if(!p||p[0]!==family||p[1]!==gear||p.length!==8||!p.slice(2).every(Number.isFinite))
    throw Error('missing form profile: '+name);
  return p;
}
// Read actual smoothed mesh rings rather than inferring volume from bone lengths.
module.exports=function formCheck(model,name,family,gear){
  const [,,minDepth,minArea,maxStep,minGrip,maxGrip,minTravel]=profile(name,family,gear);
  const V=T.Vector3;
  const curl=family==='curl';
  const legs=['squat','rdl','row'].includes(family);
  const hang=family==='hang';
  const overhead=family==='overhead';
  const shoulderBand=[],head=[];
  if(overhead||hang)model.rig.forEach((v,i)=>{
    if(v.arm===1&&v.side===1&&Math.abs(v.y-.722)<.006)shoulderBand.push(i);
    if(v.y>.89)head.push(i);
  });
  const rings={};
  if(legs)for(const [key,y] of [['knee',.260],['hip',.488],['back',.657]]){
    const ids=[];
    model.rig.forEach((v,i)=>{
      if(v.arm===0 && (key!=='knee'||v.side===1) && Math.abs(v.y-y)<.007)ids.push(i);
    });
    rings[key]=ids;
  }
  const bands=[.610,.615,.620,.625,.630].map(y=>{
    const ids=[];
    model.rig.forEach((p,i)=>{
      if(p.arm===1 && p.side===1 && Math.abs(p.y-y)<.0035)ids.push(i);
    });
    return ids;
  });
  const stats={angle:[],projection:[],depth:[],area:[],travel:[],width:[],speed:[]};
  const store=(k,x)=>(stats[k]??=[]).push(x);
  let origin,previous;
  const outward=[];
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
    store('grip',grip.position.x);
    const all=[shoulder.clone(),elbow.clone()];
    if(overhead||hang){
      const points=shoulderBand.map(i=>new V().fromArray(model.pos,3*i));
      all.push(...points,grip.position.clone());
      const cross=new V(0,0,1).cross(u).normalize();
      const span=axis=>{
        const values=points.map(p=>p.dot(axis));
        return Math.max(...values)-Math.min(...values);
      };
      const depth=span(cross);
      store('shoulderDepth',depth);
      store('shoulderArea',depth*span(cross.cross(u))*Math.PI/4);
      store('rise',shoulder.y);
      store('reach',shoulder.x);
      store('wrist',grip.position.y);
      store('shaft',grip.position.z);
      store('head',head.reduce((sum,i)=>sum+model.pos[i*3+2],0)/head.length);
      store('base',model.motion.origin.y);
      store('knee',model.motion.kneePt.z);
    }
    if(legs){
      const {origin:hip,kneePt:knee,anklePt:ankle}=model.motion;
      const thigh=hip.clone().sub(knee),shin=knee.clone().sub(ankle);
      const trunk=new V();
      model.motion.skin(trunk,0,.777,0,1);
      trunk.sub(hip);
      if(Math.abs(thigh.length()-.228)>1e-6||Math.abs(shin.length()-.213)>1e-6)
        throw Error('leg length');
      store('lean',Math.atan2(trunk.z,trunk.y));
      store('kneeAngle',interior(shin,thigh));
      store('hipZ',hip.z);
      store('shoulderZ',shoulder.z);
      store('elbowZ',elbow.z);
      for(const [key,ids] of Object.entries(rings)){
        const axis=key==='knee'?shin.clone().add(thigh):key==='hip'?thigh.clone().add(trunk):trunk.clone();
        axis.set(0,-axis.z,axis.y).normalize();
        const points=ids.map(i=>new V().fromArray(model.pos,3*i));
        all.push(...points);
        const span=a=>Math.max(...a)-Math.min(...a);
        const depth=span(points.map(p=>p.dot(axis)));
        store(key,depth);
        store(key+'Area',depth*span(points.map(p=>p.x))*Math.PI/4);
      }
    }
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
    if(frame<=32)outward.push(all);
    else if(all.some((p,i)=>p.distanceTo(outward[64-frame][i])>1e-6))throw Error('return path mismatch');
    previous=all;
    if(frame!==64)return;
    const low=k=>Math.min(...stats[k]),high=k=>Math.max(...stats[k]);
    if(process.env.FORM_STATS)console.log(name,'areaRatio='+(low('area')/high('area')).toFixed(4),...Object.keys(stats).map(k=>k+'='+low(k).toFixed(5)+'..'+high(k).toFixed(5)));
    // Artistic tolerances for this mesh, not exercise prescriptions. An
    // elliptical area proxy catches the loss of depth even when width grows.
    const errors=[];
    const ratio=k=>low(k)/high(k);
    const delta=k=>stats[k][32]-stats[k][0];
    if(Object.values(stats).some(values=>!values.length||!values.every(Number.isFinite)))errors.push('invalid samples');
    if(low('depth')<minDepth || ratio('area')<minArea)errors.push('collapsed elbow section');
    if(high('travel')<minTravel || curl&&high('travel')>.03)errors.push('upper arm excursion');
    if(Math.abs(low('grip')-minGrip)>.002||Math.abs(high('grip')-maxGrip)>.002)errors.push('grip span');
    if(legs){
      const squat=family==='squat';
      if(low('knee')<(squat?.031:.061)||ratio('kneeArea')<(squat?.44:.93))errors.push('knee collapse');
      if(low('hip')<(squat?.046:.065)||ratio('hipArea')<(squat?.46:.64))errors.push('hip collapse');
      if(low('back')<.105||ratio('backArea')<.97)errors.push('back distortion');
      if(squat&&(delta('hipZ')>-.10||delta('kneeAngle')>-100))errors.push('squat depth');
      if(family==='rdl'&&(delta('hipZ')>-.08||delta('lean')<1.2||low('angle')<170||
          low('kneeAngle')<155||delta('kneeAngle')>-10))errors.push('hinge coordination');
      if(family==='row'&&(low('lean')<1.08||high('lean')>1.16||high('lean')-low('lean')>.005||
          high('hipZ')-low('hipZ')>.002||delta('shoulderZ')>-.01||delta('elbowZ')>-.14||
          delta('angle')>-110))errors.push('row coordination');
    }
    if(hang){
      if(delta('rise')-delta('base')>-.022||delta('reach')<.006||
         low('angle')<48||high('angle')<165||delta('angle')>-100)
        errors.push('hang coordination');
      if(low('shoulderDepth')<.034||ratio('shoulderArea')<.70)
        errors.push('collapsed shoulder');
    }
    if(overhead){
      const bar=gear==='bar';
      if(low('shoulderDepth')<.034||ratio('shoulderArea')<(bar?.73:.81))
        errors.push('collapsed shoulder');
      if(delta('rise')<.023||delta('rise')>.033||delta('reach')>-.006||
          delta('angle')<(bar?110:100)||high('angle')>175||delta('wrist')<.27)
        errors.push('shoulder elbow coordination');
      if(high('base')-low('base')>.001||high('knee')-low('knee')>.001)
        errors.push('leg drive');
      if(bar&&(stats.head[0]-low('head')<.013||stats.head[32]-low('head')<.024||
          Math.abs(stats.shaft[32]-model.motion.anklePt.z)>.01))
        errors.push('head return or bar drift');
      if(!bar && (high('head')-low('head')>.002||delta('grip')>-.09))
        errors.push('seated torso or grip drift');
      for(let i=1;i<=32;i++){
        if(stats.wrist[i]<stats.wrist[i-1]-.0001||stats.angle[i]<stats.angle[i-1]-.3)
          throw Error('reversal on ascent '+i);
      }
    }
    if(family==='raise'){
      if(low('angle')<140 || high('angle')>159)errors.push('elbow flexion');
      if(high('projection')>153)errors.push('straight arm in default view');
    }
    if(high('speed')>maxStep)errors.push('discontinuous surface');
    if(errors.length)throw Error(errors.join(', '));
  };
};
module.exports.profile=profile;
