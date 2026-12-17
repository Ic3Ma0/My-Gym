const controls=document.querySelector('#controls');
const angle=document.querySelector('#angle');
let target=0, incline=0, phase=0, playing=true;
const clamp=(v,min,max)=>Math.min(max,Math.max(min,v));

function wheel(title,min,max,step,start,unit='') {
  const item=document.createElement('article');
  item.innerHTML='<label>'+title+'</label><div class="wheel" tabindex="0" role="slider">'+
    '<div class="glass"><div class="lens"></div><div class="track" aria-hidden="true"></div></div></div>';
  controls.append(item);
  const el=item.querySelector('.wheel'), track=item.querySelector('.track');
  el.setAttribute('aria-label',title);
  el.setAttribute('aria-valuemin',min);
  el.setAttribute('aria-valuemax',max);
  const nodes=Array.from({length:9},()=>track.appendChild(document.createElement('i')));
  const last=(max-min)/step;
  let value=(start-min)/step, drag=null, frame;
  const spacing=()=>el.clientWidth*.34;
  function draw(v) {
    value=clamp(v,0,last);
    const center=Math.round(value);
    const chosen=min+step*center;
    el.setAttribute('aria-valuenow',chosen);
    if(unit==='°') target=value*step;
    nodes.forEach((node,i)=>{
      const n=center+i-4, delta=n-value, weight=Math.max(0,1-Math.abs(delta));
      node.textContent=n<0||n>last?'':min+step*n+unit;
      node.style.opacity=.37+.63*weight;
      const scale=(.73+weight*(drag ? .52 : .32))*Math.min(1,el.clientWidth/160);
      node.style.transform='translate(-50%,-50%) translateX('+delta*spacing()+'px) scale('+scale+')';
    });
  }
  function snap(dest) {
    cancelAnimationFrame(frame);
    const from=value, startTime=performance.now();
    function tick(now) {
      const t=clamp((now-startTime)/175,0,1);
      draw(from+(dest-from)*(1-(1-t)**3));
      if(t<1)frame=requestAnimationFrame(tick);
    }
    frame=requestAnimationFrame(tick);
  }
  el.onpointerdown=e=>{
    if(drag||e.button!==0)return;
    cancelAnimationFrame(frame);
    el.setPointerCapture(e.pointerId);
    drag={x:e.clientX,initial:value,id:e.pointerId,offset:e.clientX-el.getBoundingClientRect().left-el.clientWidth/2};
    el.classList.add('active');
    draw(value);
  };
  el.onpointermove=e=>{
    if(drag?.id===e.pointerId) draw(drag.initial+(drag.x-e.clientX)/spacing());
  };
  function finish(e) {
    if(drag?.id!==e.pointerId)return;
    const tap=e.type==='pointerup'&&Math.abs(e.clientX-drag.x)<5;
    const shift=tap&&Math.abs(drag.offset)>spacing()/2?Math.sign(drag.offset):0;
    const dest=clamp(Math.round(value)+shift,0,last);
    drag=null;
    el.classList.remove('active');
    snap(dest);
  }
  el.onpointerup=el.onpointercancel=el.onlostpointercapture=finish;
  el.onkeydown=e=>{
    if(drag||!['ArrowLeft','ArrowRight','Home','End'].includes(e.key))return;
    e.preventDefault();
    cancelAnimationFrame(frame);
    draw(e.key==='Home'?0:e.key==='End'?last:Math.round(value)+(e.key==='ArrowLeft'?-1:1));
  };
  window.addEventListener('resize',()=>draw(value));
  draw(value);
}
wheel('组数',1,20,1,3);
wheel('次数',1,50,1,10);
wheel('单手重量 · kg',1,100,1,20);
wheel('训练凳角度',0,45,5,15,'°');

function run() {
  const press=createPress(document.querySelector('canvas'));
  const pause=document.querySelector('#pause');
  pause.onclick=()=>{
    playing=!playing;
    pause.setAttribute('aria-label',playing?'暂停':'播放');
    pause.querySelector('path').setAttribute('d',playing?'M7 5h3v14H7zm7 0h3v14h-3z':'M6 4v16l14-8z');
  };
  document.querySelector('#reset').onclick=press.reset;
  window.addEventListener('resize',press.render);
  let previous=performance.now(), dirty=true;
  function update(now) {
    const dt=clamp((now-previous)/1000,0,.1);
    previous=now;
    if(playing)phase=(phase+dt*2*Math.PI/3.2)%(2*Math.PI);
    if(playing||dirty||incline!==target) {
      incline+=(target-incline)*(1-Math.exp(-dt*22));
      if(Math.abs(target-incline)<.01)incline=target;
      angle.textContent=Math.round(incline)+'°';
      press.pose(incline,.5-.5*Math.cos(phase));
      press.render();
      dirty=false;
    }
    requestAnimationFrame(update);
  }
  update(previous);
}
try {run()} catch(error) {document.querySelector('#error').hidden=false;throw error}
