'use strict';
const canvas=document.querySelector('canvas');
let model,incline,playing=false,phase=0,previous=0,frame=0;
let speed=1;
let yaw=.56,elevation=.30,zoom=1;
let first=true,closed=false;
function schedule(){
  if(model&&!frame&&!closed)frame=requestAnimationFrame(tick);
}
function tick(now){
  frame=0;
  if(!model||!canvas.clientWidth||!canvas.clientHeight)return;
  const dt=previous?Math.min(.1,(now-previous)/1000):0;
  previous=now;
  if(playing)phase=(phase+dt*speed*2*Math.PI/3.2)%(2*Math.PI);
  model.pose(incline,.5-.5*Math.cos(phase));
  model.render(yaw,elevation,zoom);
  if(first){first=false;Bench.postMessage('ready')}
  if(playing)schedule();
  else previous=0;
}
function updateBench(play,azimuth,pitch,scale,light,slow){
  speed=slow?.5:1;
  model.theme(light);
  if(!play)previous=0;
  playing=play;
  yaw=azimuth;
  elevation=Math.max(-1.45,Math.min(1.45,pitch));
  zoom=Math.max(1,Math.min(2.5,scale));
  schedule();
}
function startBench(vertices,indices,degrees,play,light,family,equipment){
  if(closed)return;
  if(family==="pull"||family==="row")yaw=2.28;
  if(family==="rdl")yaw=1.02;
  model=createPress(canvas,vertices,indices,family,equipment);
  model.theme(light);
  incline=degrees;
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
