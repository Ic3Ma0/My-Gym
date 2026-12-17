// One transform for the implement, two independent hand frames.
function createEquipment({scene,bar,box,axle,steel,rubber,leather,trim},equipment,family){
  scene.add(bar);
  if(family==='hang'){
    bar.position.y=hangFit.height;
    axle(bar,steel,0,0,0,.009,.70);
    for(const s of [-1,1]){
      axle(bar,rubber,s*hangFit.half,0,0,.0092,.102);
      axle(bar,trim,s*.345,0,0,.013,.012);
    }
    if(equipment!=='assisted')return ()=>{};
    const pad=new T.Group();
    pad.name='kneeSupport';
    scene.add(pad);
    box(pad,leather,0,-.019,0,.25,.038,.15,.012);
    box(pad,steel,0,-.05,0,.115,.024,.11);
    const piston=box(scene,steel,0,0,0,.035,.20,.035);
    box(scene,rubber,0,.014,hangFit.hipZ-.012,.32,.028,.22);
    box(scene,steel,0,.13,hangFit.hipZ-.012,.05,.23,.05);
    return (_,motion)=>{
      pad.position.copy(motion.kneePt);
      pad.position.y-=.04034;
      pad.position.z-=.03;
      const top=pad.position.y-.057;
      piston.position.set(0,(top+.23)/2,pad.position.z);
      piston.scale.y=(top-.23)/.20;
    };
  }
  if(equipment==='bar'||equipment==='ez'){
    const curl=family==='curl',sleeve=curl?.255:.366,r=curl?.072:.107;
    if(equipment==='ez'){
      const {x,half,yaw}=ezGrip,offset=half*Math.tan(yaw);
      function segment(x0,z0,x1,z1){
        const dx=x1-x0,dz=z1-z0;
        const rod=axle(bar,steel,(x0+x1)/2,0,(z0+z1)/2,.009,Math.hypot(dx,dz)+.004);
        rod.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),new T.Vector3(dx,0,dz).normalize());
      }
      segment(-.05,0,.05,0);
      for(const s of [-1,1]){
        segment(s*.05,0,s*(x-half),offset);
        segment(s*(x-half),offset,s*(x+half),-offset);
        segment(s*(x+half),-offset,s*.239,0);
        segment(s*.239,0,s*(sleeve+.115),0);
      }
    }else axle(bar,steel,0,0,0,.009,2*sleeve+.23);
    for(const s of [-1,1]){
      axle(bar,steel,s*(sleeve+.042),0,0,.015,.137);
      axle(bar,rubber,s*sleeve,0,0,r,.037);
      axle(bar,leather,s*(sleeve+.019),0,0,r*.83,.006);
      axle(bar,trim,s*(sleeve+.026),0,0,.025,.012);
    }
  }
  if(family==='overhead'&&equipment==='db'){
    box(scene,leather,0,pullFit.seat+.00068,-.102,.184,.045,.194,.012).name='seat';
    box(scene,steel,0,.106,-.102,.042,.201,.048);
    box(scene,steel,0,.016,-.102,.045,.03,.20);
    for(const z of [-.19,-.014])box(scene,rubber,0,.016,z,.27,.032,.042);
  }
  if(equipment!=='cable')return hands=>{
    bar.position.copy(hands[0].grip.position).setX(0);
    if(equipment==='ez'){
      bar.quaternion.copy(hands[0].grip.quaternion);
      bar.rotateY(ezGrip.yaw);
    }
  };
  axle(bar,steel,0,0,0,.009,.597);
  for(const s of [-1,1])axle(bar,rubber,s*.242,0,0,.0092,.108);
  axle(bar,trim,0,0,0,.017,.046);
  box(scene,leather,0,pullFit.seat,-.102,.184,.045,.194,.012);
  box(scene,steel,0,.106,-.092,.042,.201,.048);
  box(scene,steel,0,.016,.10,.045,.03,.58);
  for(const z of [-.15,.35])box(scene,rubber,0,.016,z,.36,.032,.048);
  axle(scene,leather,0,pullFit.pad,.004,.034,.32);
  for(const s of [-1,1]){
    box(scene,steel,s*.158,.19,.004,.018,.326,.02);
    box(scene,steel,s*.102,.491,.378,.028,.95,.046);
    box(scene,steel,s*.052,.461,.344,.008,.91,.008);
  }
  const guide=pullFit.line+.028;
  box(scene,steel,0,.929,(guide+.374)/2,.036,.032,.408-guide);
  const wheels=[guide,.316].map(z=>{
    const wheel=axle(scene,rubber,0,.977,z,.028,.023);
    box(wheel,trim,0,0,.016,.004,.025,.004);
    return wheel;
  });
  box(scene,leather,0,1.005,(guide+.316)/2,.005,.005,.316-guide);
  const line=z=>box(scene,leather,0,0,z,.005,1,.005);
  const front=line(pullFit.line),rear=line(.344),stack=new T.Group();
  scene.add(stack);
  for(let i=0;i<9;i++)box(stack,i===0?steel:rubber,0,-i*.021,0,.168,.019,.067);
  function rope(line,y){
    line.scale.y=.977-y;
    line.position.y=(.977+y)/2;
  }
  return hands=>{
    bar.position.copy(hands[0].grip.position).setX(0);
    const travel=pullFit.start-bar.position.y;
    stack.position.set(0,.217+travel,.344);
    rope(front,bar.position.y);
    rope(rear,stack.position.y);
    for(const wheel of wheels)wheel.rotation.x=-travel/.028;
    return {front:front.scale.y,rear:rear.scale.y,stack:stack.position.y};
  };
}
