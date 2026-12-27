// Render separate equipment thumbnails using the upstream meshes without the body.
const fs=require('node:fs'),path=require('node:path');
const {pathToFileURL}=require('node:url');
const {chromium}=require('playwright');
const gear={
 '弹力带':'band-squat','跳箱':'box-jump','腰带深蹲机':'belt-squat','垫高台':'deficit-deadlift','杠铃片':'plate-forward-lunge','药球':'walking-lunge-with-twist','支撑架':'assisted-pistol-squat','西斯深蹲架':'machine-goblet-sissy-squat','挂片腿屈伸机':'machine-plate-loaded-leg-extension','站姿腿弯举机':'hamstring-curl','北欧挺架':'nordic-hamstring-curl','毛巾':'towel-slide-leg-curl','挂片式硬拉机':'lever-romanian-deadlift-plate-loaded','滑盘':'single-leg-slider-leg-curl','健身球':'stability-ball-leg-curl','罗马椅':'machine-45-degree-back-extension','反向挺身机':'reverse-hyperextension','髋内收机':'machine-hip-adduction','双杠':'parallel-bar-dips','下斜推胸机':'decline-machine-chest-press','挂片卧推机':'lever-lying-chest-press-plate-loaded','挂片推肩机':'machine-plate-loaded-front-military-press','侧平举机':'machine-lateral-raise','木棍':'broomstick-pass-throughs','背包':'backpack-curls','牧师凳':'ez-bar-preacher-curl','臂屈伸机':'machine-tricep-extension','卷腕器':'wrist-roller','T杠划船机':'machine-plate-loaded-t-bar-row','弓形杠铃':'lying-cambered-barbell-row','分动划船机':'hammer-strength-iso-lateral-row','负重带':'weighted-pull-ups','屈臂下拉机':'machine-lat-pullover','转体机':'selectorized-torso-rotation-machine','船长椅':'captains-chair-knee-raise','跳绳':'jump-rope','悬挂训练带':'suspension-row','泡沫轴':'thoracic-extension-over-foam-roller','跑步机':'treadmill-run','动感单车':'indoor-cycling-spin-bike','风阻单车':'assault-bike','椭圆机':'elliptical','弧步机':'arc-trainer','楼梯机':'stair-climber','攀爬机':'versaclimber','划船机':'steady-state-rowing-machine','滑雪机':'ski-erg','战绳':'battle-ropes','雪橇':'sled-push-pull','泳池':'freestyle-swim'
};
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME,args:['--enable-unsafe-swiftshader']});
 try{
 const p=await browser.newPage({offline:true,viewport:{width:180,height:202}});
 await p.addInitScript({content:'window.Bench={postMessage(){}};'});
 for(const [name,id] of Object.entries(gear)){
   await p.goto(pathToFileURL(path.resolve(process.argv[2],'index.html')).href);
   const img=await p.evaluate(async ([id,name])=>{
     startMotion(id,'male',0,false,0xd6bb87);
     while(!ready && !closed)await new Promise(r=>setTimeout(r,15));
     if(!ready)throw Error(id);
     const {group,body,props}=player.loaded;
     const box=body.boundingBox?.clone()??(body.computeBoundingBox(),body.boundingBox.clone());
     box.makeEmpty();
     group.updateMatrixWorld(true);
     group.traverse(m=>{
       if(!m.isMesh)return;
       const prop=props.some(([,o])=>o===m||o===m.parent);
       if(m.geometry===body || m.material.transparent&&name!=='泳池' || (props.length && (['垫高台','牧师凳','西斯深蹲架'].includes(name)?prop:!prop))){m.visible=false;return}
       m.geometry.computeBoundingBox();
       box.union(m.geometry.boundingBox.clone().applyMatrix4(m.matrixWorld));
     });
     if(box.isEmpty())return null;
     const cam=player.camera,center=box.getCenter(cam.position.clone());
     const distance=box.getSize(cam.position.clone()).length()*.53/Math.sin(cam.fov*Math.PI/360);
     cam.position.set(.68,.6,1).normalize().multiplyScalar(distance).add(center);cam.lookAt(center);
     player.renderer.render(player.scene,cam);
     return canvas.toDataURL('image/webp',.9).split(',')[1];
   },[id,name]);
   if(img)fs.writeFileSync(process.argv[3]+'/extra-'+id+'.webp',Buffer.from(img,'base64'));
   console.log(name,id,img?.length);
   await p.evaluate(()=>closeBench());
 }
 fs.writeFileSync(process.argv[3]+'/gear.dart',Object.entries(gear).map(([n,k])=>"  '"+n+"': 'extra-"+k+"',").join('\n'));
 }finally{await browser.close()}
})();
