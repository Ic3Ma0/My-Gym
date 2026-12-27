// Exercise the actual offline page and reuse the baseline triangle-contact probe.
const fs=require('node:fs'),path=require('node:path');
const {pathToFileURL}=require('node:url');
const {chromium}=require('playwright');
const {buildSync}=require('esbuild');
const [root,thumbs,offset,stride,filter]=process.argv.slice(2);
const lib=buildSync({stdin:{resolveDir:process.cwd(),contents:"export * from 'three';export {MeshBVH} from 'three-mesh-bvh'"},bundle:true,globalName:'TestMesh',write:false,nodePaths:require.resolve.paths('three')}).outputFiles[0].text;
const source=fs.readFileSync('tools/motion_b/mesh.cjs','utf8');
const probe=source.slice(source.indexOf('async function inspect'),source.indexOf('function verifySupports'))
 .replace(/startMotion\(id,sex,.*?;/,'');
// Use rendered frames, including interpolated poses and the return stroke.
// BVH hits below check the actual footprint, independent of the vertical gap.
function measureSupport(id,figure) {
  const sliders = {
    'single-leg-slider-leg-curl':'R','towel-slide-leg-curl':'LR',
    'body-saw':'LR','slider-adductor-slide':'R'
  };
  const sides=sliders[id];
  if(!sides && id!=='dumbbell-halo')return;
  const {body,skin,group}=player.loaded, T=TestMesh;
  const gear=[];
  group.traverse(m=>{if(m.isMesh && m.geometry!==body && !m.material.transparent)gear.push(m)});
  const vertices={L:[],R:[]};
  let offset=0;
  skin.spans.forEach((count,v)=>{
    let best=-1,label;
    for(let n=0;n<count;n++,offset++){
      const w=skin.bind[4*offset+3];
      if(w>best){best=w;label=skin.joints[skin.bones[offset]].name}
    }
    if(label==='footL'||label==='footR')vertices[label.at(-1)].push(v);
  });
  const report={};
  for(const [i,k] of [...(sides||'LR')].entries()){
    const readings=[];
    for(let f=0;f<player.frames;f++){
      player.seek(f);
      if(sides){
        group.updateMatrixWorld(true);
        const pad=gear[gear.length-sides.length+i];
        pad.geometry.computeBoundingBox();
        const top=pad.geometry.boundingBox.clone().applyMatrix4(pad.matrixWorld).max.y;
        const sole=Math.min(...vertices[k].map(v=>skin.points[v*3+1]));
        readings.push((sole-top)*1000);
      }else{
        const female=figure==='female',sign=k==='L'?-1:1,j=k==='L'?6:14;
        const local=(n,x,y,z)=>new T.Vector3(sign*x,y,z).multiplyScalar(female?1.71:1.82)
          .applyMatrix4(new T.Matrix4().set(...skin.now.slice(n*12,n*12+12),0,0,0,1));
        const elbow=female?local(j+1,.132,.646,-.035):local(j+1,.162,.641,-.032);
        const wrist=female?local(j+3,.184,.541,0):local(j+3,.212,.52,-.004);
        readings.push(wrist.clone().sub(elbow).angleTo(local(j+4,0,0,0).sub(wrist))*180/Math.PI);
      }
    }
    report[k]={min:Math.min(...readings),max:Math.max(...readings),at:readings.indexOf(Math.max(...readings)),f81:readings[81]};
  }
  return report;
}
const jobs=Object.keys(JSON.parse(fs.readFileSync(root+'/extra-index.js','utf8').slice(20,-2)));
const wanted=filter?new Set(fs.readFileSync(filter,'utf8').trim().split(/\s+/)):null;
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME,args:['--enable-unsafe-swiftshader']});
 try{
 const p=await browser.newPage({offline:true,viewport:{width:200,height:222}});
 await p.addInitScript({content:lib+';window.TestMesh=TestMesh;window.Bench={postMessage(){}};'+probe+';window.inspect=inspect;window.measureSupport='+measureSupport.toString()+';'});
 for(const [index,code] of jobs.entries()){
   if(index%+stride!==+offset || wanted&&!wanted.has(code))continue;
   const start=Date.now();
   await p.goto(pathToFileURL(path.resolve(root,'index.html')).href);
   try {
     const result=await p.evaluate(async code=>{
       const i=code.lastIndexOf('-'),id=code.slice(0,i),figure=code.slice(i+1);
       startMotion(id,figure,0,false,0xd6bb87);
       const begin=performance.now();
       while(!ready && !closed && performance.now()-begin<15000)await new Promise(r=>setTimeout(r,10));
       if(!ready||current!==id)throw Error('load');
       const ms=Math.round(performance.now()-begin);
       player.seek(Math.floor(player.frames*.34));applyView();
       player.renderer.render(player.scene,player.camera);
       const thumb=canvas.toDataURL('image/webp',.82).split(',')[1];
       let gear=false;player.loaded.group.traverse(m=>{if(m.isMesh&&m.geometry!==player.loaded.body&&!m.material.transparent)gear=true;});
       let contacts=[],links={},heads=[];
       if(gear){
         const result=await inspect([id,figure,'all']);
         links=Object.fromEntries(Object.entries(result.links).map(([k,v])=>[k,v.length]));heads=result.gear.map(o=>o.headGap);contacts=result.gear.map(({prop,contacts})=>[prop,Object.fromEntries(Object.entries(contacts).map(([k,v])=>[k,v.length]))]);
       }else{
         for(let j=0;j<player.frames;j++){
           player.seek(j);
           if(!player.loaded.skin.points.every(Number.isFinite))throw Error('skin');
         }
       }
       return {thumb,ms,support:measureSupport(id,figure),frames:player.frames,contacts,links,heads};
     },code);
     fs.writeFileSync(path.join(thumbs,code+'.webp'),Buffer.from(result.thumb,'base64'));
     delete result.thumb;
     console.log(JSON.stringify({code,...result,elapsed:Date.now()-start}));
   }catch(error){console.log(JSON.stringify({code,error:String(error).slice(0,240)}))}
   await p.evaluate(()=>closeBench());
 }
 }finally{await browser.close()}
})();
