// Exercise the bundled CPU skin solver without WebGL. Each rendered position
// is a copy of one welded point, so inspect all points once before duplication.
const fs=require('node:fs'),z=require('node:zlib');
const [dir,offset='0',stride='1',filter]=process.argv.slice(2);
const read=k=>fs.readFileSync(dir+'/'+k+'.js','utf8');
const clips={...JSON.parse(read('catalog').split('=')[1]),...JSON.parse(read('extra-index').slice(20,-2))};
const bundle=read('engine').replace('var Fi=class','var Fi=globalThis.FitSkin=class').replace('function yo(i){','globalThis.unpack=yo;globalThis.Section=hr;function yo(i){');
new Function(bundle)();
const player=read('player');
const prepare=player.includes('function continuousShoulder')?
  new Function(player.slice(player.indexOf('function continuousShoulder'),player.indexOf('let observer;'))+';return continuousShoulder')():()=>{};
const cache=new Map();
function binary(key){
 const f=JSON.parse(read(key).slice(9,-2));
 return Object.fromEntries(Object.entries(f).map(([k,v])=>[k,Uint8Array.from(z.inflateSync(Buffer.from(v,'base64'))).buffer]));
}
function measure(key){
 const [,file,rig]=clips[key][1],clip=unpack(binary(file)['clips/'+key+'.bin']);
 if(!cache.has(rig)){
  const files=binary(rig),p='rigs/'+rig;
  cache.set(rig,new Section(JSON.parse(new TextDecoder().decode(files[p+'.json'])),files[p+'.bin']));
 }
 const skin=new FitSkin(clip,cache.get(rig)),n=skin.frames,labels=[],feet=[[],[]];
 prepare(skin);
 let q=0;
 skin.spans.forEach((count,i)=>{
  let best=-1,j;
  for(let h=0;h<count;h++,q++)if(skin.bind[4*q+3]>best){best=skin.bind[4*q+3];j=skin.bones[q]}
  const name=skin.joints[j].name;labels.push(name);
  if(name==='footL'||name==='footR')feet[+(name==='footR')].push(i*3+1);
 });
 // A fast rigid translation cancels between neighbours. Measure changes
 // of local edge vectors as well as individual point acceleration.
 const neighbour=new Int32Array(labels.length).fill(-1);
 skin.triangles.forEach((v,i)=>{neighbour[v]=skin.triangles[i%3===2?i-2:i+1]});
 let local=[0],shoulder=[0],arm=[0],prev,last,peak=[0],acc=[0],seam=0,min=[[Infinity],[Infinity]],alerts=[];
 for(let f=-2;f<n;f++){
  skin.pose((n+f)%n);
  const a=skin.points;
  if(f>=0){
   let top=0,v=0,max=0,u=0;
   for(let i=0;i<a.length;i+=3){
    let x=a[i]-prev[i],y=a[i+1]-prev[i+1],zz=a[i+2]-prev[i+2],d=x*x+y*y+zz*zz;
    const j=neighbour[i/3]*3;
    if(j>=0){
     const dx=x-a[j]+prev[j],dy=y-a[j+1]+prev[j+1],dz=zz-a[j+2]+prev[j+2];
     const delta=dx*dx+dy*dy+dz*dz;
     if(delta>local[0])local=[delta,f,labels[i/3],labels[j/3]];
    }
    if(d>top){top=d;v=i/3}
    x+=last[i]-prev[i];y+=last[i+1]-prev[i+1];zz+=last[i+2]-prev[i+2];d=x*x+y*y+zz*zz;
    if(d>max){max=d;u=i/3}
    if(skin.arm[i/3]&&d>arm[0])arm=[d,f,labels[i/3]];
    if(d>shoulder[0]&&labels[i/3]==='chest')shoulder=[d,f,labels[i/3]];
   }
   const mm=d=>Math.round(Math.sqrt(d)*10000)/10;
   if(mm(top)>peak[0])peak=[mm(top),f,labels[v]];
   if(mm(max)>acc[0])acc=[mm(max),f,labels[u]];
   if(!f)seam=mm(top);
   if(mm(max)>45)alerts.push([f,mm(max),labels[u]]);
   feet.forEach((vs,k)=>{for(const i of vs)if(a[i]*1000<min[k][0])min[k]=[a[i]*1000,f]});
  }
  last=prev;prev=a.slice();
 }
 for(const v of [arm,shoulder,local])v[0]=Math.round(Math.sqrt(v[0])*10000)/10;
 return {key,n,local,arm,shoulder,peak,acc,seam,min,alerts};
}
const wanted=filter&&fs.readFileSync(filter,'utf8').trim().split(/\s+/);
Object.keys(clips).forEach((k,i)=>{if(i%+stride===+offset&&(!wanted||wanted.includes(k)))console.log(JSON.stringify(measure(k)))});
