const $=q=>document.querySelector(q);
const canvas=$('canvas'),cache=[];
const motions=[
  ['curl','ez','肱二头肌',[[.2,.40],[1.47,-.49],[.32,.33]]],
  ['press','db','胸大肌',[[.80,.57],[.18,1.06],[.52,.34]]],
  ['row','bar','背阔肌',[[2.37,.30],[2.86,.95],[.45,.16]]]
];
const state={action:0,view:0,detail:true,previous:false,light:true,active:true,phase:.29,slow:false,
  playing:!matchMedia('(prefers-reduced-motion: reduce)').matches};
let renderer,model,last=0,pending=false;
function reset(){
  [state.yaw,state.pitch]=motions[state.action][3][state.view];
  state.zoom=1;
}
function draw(){
  const {action,view,detail,light,active,phase,yaw,pitch,zoom}=state;
  model=cache[action]??=studioModel(...motions[action].slice(0,2));
  const w=canvas.clientWidth,h=canvas.clientHeight;
  if(!w||!h)return;
  const ratio=renderer.getPixelRatio();
  if(canvas.width!==Math.floor(w*ratio)||canvas.height!==Math.floor(h*ratio))renderer.setSize(w,h,false);
  model.pose(.5-.5*Math.cos(phase*2*Math.PI),detail,light,active,state.previous);
  model.frame(view,yaw,pitch,zoom,w/h);
  renderer.render(model.scene,model.camera);
  $('#time').value=Math.round(phase*1000);
}
function tick(now){
  pending=false;
  if(state.playing&&last)state.phase=(state.phase+Math.min(100,now-last)/(state.slow?6400:3200))%1;
  last=state.playing?now:0;
  draw();
  if(state.playing)schedule();
}
function schedule(){
  if(!pending){pending=true;requestAnimationFrame(tick)}
}
function sync(){
  for(const [id,index] of [['moves',state.action],['versions',state.detail?(state.previous?1:2):0],['shots',state.view]])
    [...$('#'+id).children].forEach((b,i)=>b.setAttribute('aria-pressed',i===index));
  $('#before').hidden=$('#contour').hidden=state.action!==0;
  $('#after').textContent=state.action===0?'修后':'精细版';
  $('#gold span').textContent=motions[state.action][2];
  $('#gold').setAttribute('aria-pressed',state.active);
  $('#speed').setAttribute('aria-pressed',state.slow);
  $('#speed').textContent=state.slow?'0.5×':'1×';
  $('#theme').textContent=state.light?'深色':'浅色';
  document.documentElement.classList.toggle('dark',!state.light);
  $('#play').setAttribute('aria-label',state.playing?'暂停':'播放');
  $('#play path').setAttribute('d',state.playing?'M6 4h4v16H6zm8 0h4v16h-4z':'M6 3v18l15-9z');
  schedule();
}
for(const [id,key] of [['moves','action'],['versions','detail'],['shots','view']])
  [...$('#'+id).children].forEach((b,i)=>b.onclick=()=>{
    state[key]=key==='detail'?!!i:i;
    if(key==='detail')state.previous=i===1;
    else {
      if(state.action!==0)state.previous=false;
      reset();
    }
    sync();
  });
for(const [id,key] of [['play','playing'],['gold','active'],['theme','light'],['speed','slow']])
  $('#'+id).onclick=()=>{state[key]=!state[key];sync()};
$('#contour').onclick=()=>{
  Object.assign(state,{playing:false,view:1,phase:.115,yaw:1.32,pitch:.19,zoom:2.05});
  sync();
};
$('#reset').onclick=()=>{reset();schedule()};
$('#time').oninput=e=>{state.playing=false;state.phase=e.target.value/1000;sync()};
window.onkeydown=e=>{
  if(e.code==='Space'&&!e.repeat&&!e.target.matches('input,button')){e.preventDefault();$('#play').click()}
};
const pointers=new Map();
const span=()=>{const [a,b]=pointers.values();return Math.hypot(a.x-b.x,a.y-b.y)};
function zoom(f){state.zoom=Math.min(3.5,Math.max(.72,state.zoom*f));schedule()}
canvas.onpointerdown=e=>{canvas.setPointerCapture(e.pointerId);pointers.set(e.pointerId,e)};
canvas.onpointermove=e=>{
  const prev=pointers.get(e.pointerId);
  if(!prev)return;
  const old=pointers.size===2?span():0;
  pointers.set(e.pointerId,e);
  if(pointers.size===1){
    state.yaw-=(e.x-prev.x)*.011;
    state.pitch=Math.min(1.53,Math.max(-.65,state.pitch+(e.y-prev.y)*.009));
    schedule();
  }else if(old)zoom(span()/old);
};
canvas.onlostpointercapture=canvas.onpointercancel=canvas.onpointerup=e=>pointers.delete(e.pointerId);
canvas.onwheel=e=>{e.preventDefault();zoom(Math.exp(-e.deltaY*.0018))};
try{
  renderer=new T.WebGLRenderer({canvas,alpha:true,antialias:true});
  renderer.setPixelRatio(Math.min(2,devicePixelRatio));
  reset();sync();draw();
  new ResizeObserver(schedule).observe(canvas);
}catch(e){$('#error').hidden=false;throw e}
