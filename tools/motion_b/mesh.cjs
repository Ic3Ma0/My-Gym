// Test-only: Playwright, esbuild, three 0.170.0 and three-mesh-bvh 0.8.3.
const {chromium} = require('playwright');
const {buildSync} = require('esbuild');
const {pathToFileURL} = require('node:url');
const fs = require('node:fs');
const assert = require('node:assert/strict');
const lib = buildSync({
  stdin:{resolveDir:process.cwd(),contents:"export * from 'three';export {MeshBVH} from 'three-mesh-bvh'"},
  bundle:true,globalName:'TestMesh',write:false,nodePaths:require.resolve.paths('three'),
}).outputFiles[0].text;
async function inspect([id,sex,region]) {
  startMotion(id,sex,id.includes('incline-bench-press')?30:0,false,0xd6bb87);
  while(!ready) {
    if (closed) throw Error('load failed');
    await new Promise(r=>setTimeout(r,20));
  }
  const {body,skin,group}=player.loaded,T=TestMesh;
  // Select triangles by dominant skin weight, including mixed boundary faces.
  let cursor=0;
  const labels=Array.from(skin.spans,n=>{
    let best=-1,name;
    for(let j=0;j<n;j++,cursor++){
      const w=skin.bind[4*cursor+3];
      if(w>best){best=w;name=skin.joints[skin.bones[cursor]].name;}
    }
    return name;
  });
  if (region==='all' && requested!==id) throw Error(requested+' != '+id);
  const match=new RegExp(region==='all'?'.':region);
  // Pinned body-overhead-male topology. Walk from each distal tip
  // along the surface, not through the neighbouring index finger.
  const thumb = region==='thumbL'||region==='thumbR';
  const patch = new Set([region==='thumbL'?63:21736]);
  const distal=new Set();
  if(thumb){
    const links = new Map(),balance = new Map();
    for(let i=0;i<body.index.count;i+=3){
      const tri=Array.from(body.index.array.subarray(i,i+3),v=>skin.weld[v]);
      for(let j=0;j<3;j++){
        const a=tri[j], b=tri[(j+1)%3], edge=Math.min(a,b)+','+Math.max(a,b);
        balance.set(edge,(balance.get(edge)??0)+(a<b?1:-1));
      }
      for(const v of tri){
        if(!links.has(v))links.set(v,new Set());
        for(const w of tri)links.get(v).add(w);
      }
    }
    for(let i=0;i<15;i++){
      for(const v of [...patch])for(const w of links.get(v))patch.add(w);
      if(i===6)for(const v of patch)distal.add(v);
    }
    for(const [edge,count] of balance){
      if(count && edge.split(',').some(v=>patch.has(Number(v))))throw Error('open thumb '+edge);
    }
    if([...patch].some(v=>labels[v]!==region.replace('thumb','grip')))throw Error('wrong hand');
  }
  const index=[];
  for(let i=0;i<body.index.count;i+=3){
    const tri=Array.from(body.index.array.subarray(i,i+3));
    if(tri.some(v=>thumb?patch.has(skin.weld[v]):match.test(labels[skin.weld[v]]))) index.push(...tri);
  }
  if(!index.length) throw Error(region);
  const target=new T.BufferGeometry();
  target.setAttribute('position',body.attributes.position);
  target.setIndex(index);
  const tree=new T.MeshBVH(target);
  const gear=[];
  let minGap=Infinity,maxGap=0,crossings=0;
  let full,minThickness=Infinity;
  if(thumb){
    full=body.clone();
    full.setAttribute('position',body.attributes.position);
    full.clearGroups();
    full.boundsTree=new T.MeshBVH(full);
  }
  group.traverse(m=>{
    if (!m.isMesh||m.geometry===body||m.material.transparent) return;
    const g=m.geometry.clone();
    g.clearGroups();
    g.boundsTree=new T.MeshBVH(g);
    gear.push({m,g,hits:[],contacts:{},prop:player.loaded.props.some(([,o])=>o===m||o===m.parent)});
  });
  const links={},offsets=[],line=new T.Line3(),transform=new T.Matrix4();
  const boxA=new T.Box3(),boxB=new T.Box3();
  for(let i=0;i<player.frames;i++){
    player.seek(i);
    group.updateMatrixWorld(true);
    if(!body.attributes.position.array.every(Number.isFinite))throw Error('skin');
    tree.refit();
    if(thumb){
      // Sample widths in many directions so merely rotating the flattened
      // digit cannot pass. Include the known collapse direction explicitly.
      const k=(region==='thumbL'?10:18)*12;
      const points=[...distal].map(v=>new T.Vector3().fromArray(skin.points,v*3));
      for(let n=0;n<=96;n++){
        const y=n/48-1,r=Math.sqrt(1-y*y),a=n*2.399963;
        const normal=n===96?
          new T.Vector3(...[0,4,8].map(i=>.8*skin.now[k+i+2]-.6*skin.now[k+i+1])).normalize():
          new T.Vector3(r*Math.cos(a),y,r*Math.sin(a));
        const heights=points.map(v=>normal.dot(v));
        minThickness=Math.min(minThickness,1000*(Math.max(...heights)-Math.min(...heights)));
      }
      full.boundsTree.refit();
      tree.bvhcast(full.boundsTree,new T.Matrix4(),{intersectsTriangles(a,b,j,k){
        for(let u=0;u<3;u++)for(let v=0;v<3;v++)
          if(skin.weld[target.index.getX(j*3+u)]===skin.weld[full.index.getX(k*3+v)])return false;
        if(a.intersectsTriangle(b,line))crossings++;
        return false;
      }});
      if(!['barbell-overhead-press','selectorized-overhead-press-machine'].includes(id)) {
        // The added clips include unilateral lifts and bare hands. Check
        // thumb topology here, individual grip targets in the catalog audit.
        continue;
      }
      const {m,g}=gear[id==='barbell-overhead-press'?0:17];
      const gap=1000*tree.closestPointToGeometry(g,m.matrixWorld).distance;
      minGap=Math.min(gap,minGap);
      maxGap=Math.max(gap,maxGap);
      continue;
    }
    // Test physical assembly separately from body contact. An overlapping
    // bounding box alone does not establish a pad-to-strut connection.
    if(region==='all'){
      let crown=-Infinity;
      for(let v=0;v<labels.length;v++)if(labels[v]==='head')
        crown=Math.max(crown,skin.points[v*3+1]);
      offsets.push(crown);
      for(const [j,a] of gear.entries()){
        if(a.prop||!a.m.visible)continue;
        if(!a.g.boundingBox)a.g.computeBoundingBox();
        boxA.copy(a.g.boundingBox).applyMatrix4(a.m.matrixWorld);
        for(let k=j+1;k<gear.length;k++){
          const b=gear[k];
          if(b.prop||!b.m.visible)continue;
          if(!b.g.boundingBox)b.g.computeBoundingBox();
          boxB.copy(b.g.boundingBox).applyMatrix4(b.m.matrixWorld);
          if(!boxA.intersectsBox(boxB))continue;
          transform.copy(a.m.matrixWorld).invert().multiply(b.m.matrixWorld);
          if(a.g.boundsTree.intersectsGeometry(b.g,transform))
            (links[j+'-'+k]??=[]).push(i);
        }
      }
    }
    for(const item of gear){
      const {m,g,hits,contacts}=item;
      if(!m.matrixWorld.elements.every(Number.isFinite)) throw Error('equipment');
      if (!m.visible) continue;
      if(region!=='all'){
        if(tree.intersectsGeometry(g,m.matrixWorld)) hits.push(i);
        continue;
      }
      tree.bvhcast(g.boundsTree,m.matrixWorld,{intersectsTriangles(a,b,j){
        boxA.makeEmpty().expandByPoint(a.a).expandByPoint(a.b).expandByPoint(a.c);
        boxB.makeEmpty().expandByPoint(b.a).expandByPoint(b.b).expandByPoint(b.c);
        if(boxA.intersectsBox(boxB) && a.intersectsTriangle(b,line)){
          for(let k=0;k<3;k++){
            const joint=labels[skin.weld[target.index.getX(j*3+k)]];
            if(joint==='head'){
              item.headGap=Math.min(item.headGap??Infinity,offsets[i]-Math.max(line.start.y,line.end.y));
            }
            const frames=contacts[joint]??=[];
            if(frames.at(-1)!==i) frames.push(i);
          }
        }
        return false;
      }});
    }
  }
  if(region==='all')return {id,sex,frames:player.frames,links,gear:gear.map(({prop,contacts,headGap})=>({prop,contacts,headGap}))};
  if(thumb)return {id,sex,region,minThickness,crossings,frames:player.frames,
    ...(Number.isFinite(minGap)?{minGap,maxGap}:{})};
  return {id,sex,region,frames:player.frames,gear:gear.length,
    hits:gear.map(({hits},i)=>[i,hits]).filter(([,h])=>h.length)};
}
function verifySupports({id,sex,frames,gear,links}){
  // The rig's "head" influence extends down to the neck. Require contact
  // well below the crown even for previously approved support meshes.
  for(const part of gear)if(part.contacts.head)
    assert(part.headGap>.19,id+' '+sex+' high head contact');
  const cycle=Array.from({length:frames},(_,i)=>i);
  const required={
    // plate -> axle -> lever
    'machine-hip-thrust':['2-8','4-8','5-9','7-9'],
    'machine-seated-calf-raise':['2-10','6-10','4-11','7-11'],
    'glute-kickback-machine':['2-5','4-5'],
    // Moving shoulder-press assembly and its frame.
    'selectorized-overhead-press-machine':['9-17','10-17','11-17','12-17','13-17','14-17','15-17'],
    // pad -> lever -> crossmember -> tower, plus the two moving grips
    'standing-calf-raise-machine':['1-2','3-4','2-5','4-6','2-9','4-9','9-10','5-7','6-8'],
  }[id]??[];
  for(const edge of required)
    assert.deepEqual(links[edge],cycle,'detached '+id+' '+sex+' '+edge);
  if(id==='selectorized-overhead-press-machine'){
    assert.equal(frames,102);
    for(const side of ['L','R'])
      assert.deepEqual(gear[17].contacts['grip'+side],cycle,'missing press grip '+side);
  }
  if(id==='standing-calf-raise-machine'){
    assert.equal(frames,84);
    for(const [pad,side,handle] of [[1,'L',7],[3,'R',8]]){
      const contact=gear[pad].contacts;
      if(sex==='female'){
        assert(!contact.head);
        for(const joint of ['chest','upper'+side])
          assert.deepEqual(contact[joint],cycle,'missing shoulder support '+side);
      }else{
        // Male trapezius triangles have dominant head weight (see crown check).
        assert.deepEqual(contact.head,cycle,'missing trapezius contact '+side);
      }
      assert.deepEqual(gear[handle].contacts['grip'+side],cycle,'missing grip '+side);
    }
  }
}

// Replay a complete JSONL run, including runs split across local processes.
function verify(reports,keys){
  assert.deepEqual(reports.map(r=>r.id+'-'+r.sex).sort(), [...keys].sort());
  const expected=JSON.parse(fs.readFileSync(__dirname+'/supports.json'));
  reports.forEach(verifySupports);
  let count=0,frames=0;
  for(const {id,sex,gear,frames:n} of reports){
    const props=gear.filter(g=>g.prop);
    const support=gear.flatMap(({prop,contacts},i)=>prop||!Object.keys(contacts).length?[]:
      [i+':'+Object.keys(contacts).sort().join(',')]).join(' ');
    assert.equal(support,expected[id+'-'+sex]??'',id+'-'+sex+' support contact changed');
    if(!props.length) continue;
    count++;
    frames+=n;
    const one=id==='dumbbell-single-arm-row';
    const pair=id.startsWith('dumbbell-')&&!one;
    const label=id+'-'+sex;
    assert.equal(props.length,pair?2:1,label);
    if(id==='dumbbell-alternating-forward-lunge') assert.equal(n,168);
    if(id==='dumbbell-curl') assert.equal(n,102);
    props.forEach(({contacts},i)=>{
      const hands=pair||one?[i?'gripR':'gripL']:['gripL','gripR'];
      for(const hand of hands)
        assert.deepEqual(contacts[hand],Array.from({length:n},(_,f)=>f),label+' '+hand);
      for(const joint of Object.keys(contacts)){
        // Hip thrust: the bar rests on the lap. No other free weight may
        // cross any non-grip triangle, including faces at joint boundaries.
        if(id==='barbell-hip-thrust' && /^thigh[LR]$/.test(joint)) continue;
        assert(hands.includes(joint),label+' '+joint);
      }
    });
  }
  assert.equal(count,64);
  assert.equal(frames,6876);
  console.error('PASS',reports.length,'clips,',count,'free weights,',frames,'frames');
}
(async()=>{
  const mode=process.argv[2];
  const catalog=JSON.parse(fs.readFileSync('assets/motion-b/catalog.js','utf8').split('=')[1]);
  const keys=Object.keys(catalog);
  const extra=JSON.parse(fs.readFileSync('assets/motion-b/extra-index.js','utf8').slice(20,-2));
  const all={...catalog,...extra};
  assert.equal(Object.keys(all).length,keys.length+Object.keys(extra).length);
  const overhead=Object.keys(all).filter(k=>all[k][1].includes('body-overhead-male')).map(k=>k.slice(0,-5));
  for(const id of ['selectorized-overhead-press-machine','barbell-overhead-press'])assert(overhead.includes(id));
  if(mode==='--verify') return verify(fs.readFileSync(process.argv[3],'utf8').trim().split('\n').map(JSON.parse),keys);
  const reports=[];
  const browser=await chromium.launch({executablePath:process.env.CHROME,args:['--enable-unsafe-swiftshader']});
  try{
    const p=await browser.newPage({offline:true,viewport:{width:460,height:430}});
    await p.addInitScript({content:lib+';window.TestMesh=TestMesh;window.Bench={postMessage(){}}'});
    const jobs=mode==='--thumbs'?overhead
      .flatMap(id=>['thumbL','thumbR'].map(side=>[id,'male',side])):
      mode==='--pads'?['female','male'].map(s=>['standing-calf-raise-machine',s,'all']):
      mode==='--all'?keys.map(k=>{
      const i=k.lastIndexOf('-');
      return [k.slice(0,i),k.slice(i+1),'all'];
    }):mode?JSON.parse(fs.readFileSync(process.argv[2])):
      ['female','male'].flatMap(s=>['^(?!grip)','^gripL','^gripR'].map(region=>
        ['dumbbell-curl',s,region]));
    for(const job of jobs){
      await p.goto(pathToFileURL('assets/motion-b/index.html').href);
      const report=await p.evaluate(inspect,job);
      console.log(JSON.stringify(report));
      if(mode==='--thumbs'){
        assert.equal(report.crossings,0,report.id);
        assert(report.minThickness>10);
        if(catalog[report.id+'-male']){
          assert.equal(report.frames,102);
          assert(report.maxGap<1);
        }
      }
      if(mode==='--pads')verifySupports(report);
      if(mode==='--all')reports.push(report);
      if(!process.argv[2]){
        assert.equal(report.gear,2);
        assert.equal(report.frames,102);
        // Only the holding hand may touch a weight, on every rendered frame.
        const side=['^gripL','^gripR'].indexOf(report.region);
        assert.deepEqual(report.hits,side<0?[]:[[side,Array.from({length:102},(_,i)=>i)]]);
      }
      await p.evaluate(()=>closeBench());
    }
    if(mode==='--all') verify(reports,keys);
  }finally{await browser.close();}
})();
