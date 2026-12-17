'use strict';
const canvas=document.querySelector('canvas');
let model,angle,target,playing=false,phase=0,previous=0,frame=0;
let yaw=.88,elevation=.30,zoom=1;
let first=true,closed=false;
function schedule(){
  if(model&&!frame&&!closed)frame=requestAnimationFrame(tick);
}
function tick(now){
  frame=0;
  if(!model||!canvas.clientWidth||!canvas.clientHeight)return;
  const dt=previous?Math.min(.1,(now-previous)/1000):0;
  previous=now;
  if(playing)phase=(phase+dt*2*Math.PI/3.2)%(2*Math.PI);
  angle+=(target-angle)*(1-Math.exp(-dt*22));
  if(Math.abs(target-angle)<.01)angle=target;
  model.pose(angle,.5-.5*Math.cos(phase));
  model.render(yaw,elevation,zoom);
  if(first){first=false;Bench.postMessage('ready')}
  if(playing||target!==angle)schedule();
  else previous=0;
}
function updateBench(degrees,play,azimuth,pitch,scale,light){
  model.theme(light);
  target=Math.min(45,Math.max(0,degrees));
  playing=play;
  yaw=azimuth;
  elevation=Math.max(.03,Math.min(1.45,pitch));
  zoom=Math.max(1,Math.min(2.5,scale));
  schedule();
}
function startBench(vertices,indices,degrees,play,light){
  if(closed)return;
  model=createPress(canvas,vertices,indices);
  model.theme(light);
  angle=target=degrees;
  playing=play;
  schedule();
}
function closeBench(){
  closed=true;
  cancelAnimationFrame(frame);
  observer.disconnect();
  if(model)model.dispose();
  model=null;
}
canvas.addEventListener('webglcontextlost',()=>{if(!closed)Bench.postMessage('failed')});
const observer=new ResizeObserver(schedule);
observer.observe(canvas);
window.addEventListener('pagehide',closeBench);
Bench.postMessage('load');
