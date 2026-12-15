"use strict";
const $ = (s) => document.querySelector(s);
const canvas = $("canvas"),
  gl = canvas.getContext("webgl2", { antialias: true });
const muscles = [
  "",
  "胸",
  "背",
  "肩",
  "肱二头肌",
  "肱三头肌",
  "核心",
  "股四头肌",
  "腘绳肌",
  "臀",
  "小腿",
];
// Date, exercise, load, reps, primary and assistants.
const log = [
  ["今天", "平板杠铃卧推", 60, [8, 8, 7], 1, 3, 5],
  ["今天", "上斜哑铃卧推", 20, [10, 9, 8], 1, 3, 5],
  ["2 天前", "高位下拉", 45, [10, 10, 9, 8], 2, 4],
  ["4 天前", "杠铃深蹲", 70, [8, 8, 8], 7, 9],
  ["4 天前", "坐姿腿弯举", 30, [12], 8],
];
function records(id) {
  return log.filter((row) => row.slice(4).includes(id));
}
const counts = muscles.map((_, id) =>
  records(id).reduce(
    (n, row) => n + row[3].length * (id === row[4] ? 1 : 0.5),
    0,
  ),
);
const target = (id) => (id <= 2 ? 6 : 4);
function details(id) {
  if (!muscles[id]) return;
  $("#name").textContent =
    muscles[id] + " · " + counts[id] + " / " + target(id) + " 组";
  $("#detail").innerHTML =
    "<p>近 7 天示例 · 主练计 1 组，协同计半组</p>" +
    (records(id)
      .map(
        ([day, label, kg, reps, primary]) =>
          `<article><div class="row">${label}<b>${id === primary ? "主练" : "协同"}</b></div><small>${day} · ${reps.length} 组</small><br>${kg} kg × ${reps.join(" / ")} 次</article>`,
      )
      .join("") || "<article>近 7 天还没有练到这里</article>");
  $("dialog").showModal();
}
$("#close").onclick = () => $("dialog").close();
const vs = `#version 300 es
layout(location=0) in vec3 position;
layout(location=1) in vec3 normal;
layout(location=2) in float visibility;
out float ao;
uniform vec4 camera;
out vec3 p,n;
vec3 rotate(vec3 v){
 float c=cos(camera.x),s=sin(camera.x);
 vec3 t=vec3(c*v.x+s*v.z,v.y,c*v.z-s*v.x);
 c=cos(camera.y);s=sin(camera.y);
 return vec3(t.x,c*t.y-s*t.z,c*t.z+s*t.y);
}
void main(){
 ao=visibility/30000.;
 p=position/30000.;
 n=rotate(normal/30000.);
 vec3 v=rotate(p-vec3(0,.5,.025));
 gl_Position=vec4(v.xy*camera.zw,-v.z,1.);
}`;
const fs = `#version 300 es
precision highp float;
in vec3 p,n;
in float ao;
uniform int picking;
uniform int tier[11];
out vec4 frag;
// Signed distances on the posed surface. Positive values are inside a muscle.
float sq(float v){return v*v;}
float rounded(float a,float b,float r){
 float h=max(0.,r-abs(a-b))/r;
 return min(a,b)-.25*r*h*h;
}
float band(float u,float lo,float hi){return min(u-lo,hi-u);}
void main(){
 float x=abs(p.x),y=p.y,z=p.z;
 float armLine=.096+.022*(1.-smoothstep(.51,.68,y))-.024*smoothstep(.748,.805,y);
 bool arm=x>armLine && y>.40;
 float d=-1.;
 int id=0;
 if(arm){
   float seam=.761-.48*(x-.103)-.12*abs(z-.01);
   if(y>seam){
     id=3;
     d=min(y-seam,.826-9.*sq(x-.097)-y);
     d=rounded(d,x-.077-.5*(.806-y),.018);
   }else if(y>.629){
     float split=z-.011-.15*(x-.132);
     id=split>0.?4:5;
     float axis=x-.128+.29*(y-.7);
     d=rounded(band(y,.646+15.*sq(axis),seam-.001),abs(split),.015);
     d=rounded(d,.031-abs(axis)-3.2*sq(y-.703),.013);
   }
 }else if(y>.568){
   if(z<.009){
     id=2;
     float top=.844-.49*x;
     float base=.611+.54*x+6.5*sq(x);
     d=rounded(band(y,base,top),band(x,.001,.097-3.9*sq(y-.736)),.022);
     d=min(d,.115-.51*(y-.748)-x);
   }else if(y>.71){
     id=1;
     float top=.794-1.9*sq(x-.031);
     float base=.716+6.8*sq(x-.054);
     d=rounded(band(y,base,top),band(x,.001,.095-10.*sq(y-.747)),.020);
     d=min(d,z-.025);
   }else{
     id=6;
     d=min(band(y,.572+.64*x,.709),.063-x);
   }
 }else if(y>.469 && z<.008){
   id=9;
   d=rounded(band(y,.474+4.*sq(x-.054),.562-3.*sq(x-.015)),band(x,.001,.104-6.*sq(y-.502)),.026);
   d=rounded(d,.006-z,.022);
 }else if(y>.275){
   float axis=x-.057+.083*(y-.398);
   id=z>.017?7:8;
   float top=id==7?.478+.60*(x-.052):.472-2.1*sq(x-.05);
   float base=.296+.006*cos(125.*axis);
   d=rounded(band(y,base,top),.051-abs(axis)-1.55*sq(y-.418),.026);
   d=rounded(d,abs(z-.017),.016);
 }else if(y>.088){
   id=10;
   d=min(band(y,.123,.268),.033-abs(x-.074)-2.2*sq(y-.206));
 }
 if(picking==1){frag=vec4(d>-.012?float(id)/255.:0.,0,0,1);return;}
 vec3 N=normalize(n);
 float key=max(0.,dot(N,normalize(vec3(-.36,.92,.38))));
 float edge=max(0.,dot(N,normalize(vec3(.62,.73,-.42))));
 float rim=pow(max(0.,1.-abs(N.z)),2.4);
 float light=(.365+.27*key+.41*edge+.58*rim)*pow(max(.08,ao),1.28);
 float cloth=1.;
 if(!arm && y>.396 && y<.573)cloth=y>.558||y<.402?.69:.89;
 if(y>=.573 && y<.841 && (x<.112 || y>.755) && y<.815+.42*x)cloth=.93;
 if(y<.072)cloth=y<.009?.87:.74;
 vec3 color=vec3(.48,.477,.47)*light*cloth;
 int t=tier[id];
 if(t>0){
   vec3 gold=t==3?vec3(1.,.89,.67):t==2?vec3(.96,.73,.37):vec3(.72,.49,.24);
   float coverage=.94*smoothstep(-.002,.006,d);
   color=mix(color,gold*min(1.05,.11+1.18*light),coverage);
 }
 frag=vec4(color,1.);
}`;
const program = gl.createProgram();
for (const [type, src] of [
  [gl.VERTEX_SHADER, vs],
  [gl.FRAGMENT_SHADER, fs],
]) {
  const shader = gl.createShader(type);
  gl.shaderSource(shader, src);
  gl.compileShader(shader);
  if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS))
    throw Error(gl.getShaderInfoLog(shader));
  gl.attachShader(program, shader);
}
gl.linkProgram(program);
if (!gl.getProgramParameter(program, gl.LINK_STATUS))
  throw Error(gl.getProgramInfoLog(program));
gl.useProgram(program);
function buffer(type, encoded) {
  const bytes = Uint8Array.from(atob(encoded), (c) => c.charCodeAt(0));
  gl.bindBuffer(type, gl.createBuffer());
  gl.bufferData(type, bytes, gl.STATIC_DRAW);
  return bytes.length / 2;
}
buffer(gl.ARRAY_BUFFER, vertices);
const count = buffer(gl.ELEMENT_ARRAY_BUFFER, indices);
for (let i = 0; i < 2; i++) {
  gl.enableVertexAttribArray(i);
  gl.vertexAttribPointer(i, 3, gl.SHORT, false, 14, i * 6);
}
gl.enableVertexAttribArray(2);
gl.vertexAttribPointer(2, 1, gl.SHORT, false, 14, 12);
gl.enable(gl.DEPTH_TEST);
gl.disable(gl.DITHER);
const uniform = (k) => gl.getUniformLocation(program, k);
const camera = uniform("camera"),
  picking = uniform("picking"),
  tier = uniform("tier[0]");
let yaw = 0,
  pitch = 0,
  highlight = true,
  drag = null;
function draw(pick = false) {
  const w = canvas.width,
    h = canvas.height;
  gl.viewport(0, 0, w, h);
  gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
  const scale = Math.min(1.84, (4.6 * w) / h);
  gl.uniform4f(
    camera,
    (yaw * Math.PI) / 180,
    (pitch * Math.PI) / 180,
    (scale * h) / w,
    scale,
  );
  gl.uniform1i(picking, Number(pick));
  gl.uniform1iv(
    tier,
    counts.map((n, i) =>
      !n || !highlight ? 0 : n >= target(i) ? 3 : n >= target(i) / 2 ? 2 : 1,
    ),
  );
  gl.drawElements(gl.TRIANGLES, count, gl.UNSIGNED_SHORT, 0);
}
function view(y, p) {
  yaw = ((y % 360) + 360) % 360;
  pitch = Math.max(-48, Math.min(48, p));
  $("#angle").textContent =
    (Math.round(yaw) % 360) + "° / " + Math.round(pitch) + "°";
  document
    .querySelectorAll("[data-y]")
    .forEach((b) =>
      b.setAttribute(
        "aria-pressed",
        yaw === Number(b.dataset.y) && pitch === 0,
      ),
    );
  draw();
}
function resize() {
  if (!canvas.clientWidth) return;
  const ratio = Math.min(devicePixelRatio, 3);
  canvas.width = canvas.clientWidth * ratio;
  canvas.height = canvas.clientHeight * ratio;
  view(yaw, pitch);
}
new ResizeObserver(resize).observe(canvas);
function pick(e) {
  const rect = canvas.getBoundingClientRect(),
    pixel = new Uint8Array(4);
  draw(true);
  gl.readPixels(
    Math.floor(((e.clientX - rect.left) * canvas.width) / rect.width),
    canvas.height -
      1 -
      Math.floor(((e.clientY - rect.top) * canvas.height) / rect.height),
    1,
    1,
    gl.RGBA,
    gl.UNSIGNED_BYTE,
    pixel,
  );
  draw();
  details(pixel[0]);
}
canvas.onpointerdown = (e) => {
  if (drag || e.button !== 0) return;
  canvas.setPointerCapture(e.pointerId);
  drag = {
    id: e.pointerId,
    x: e.clientX,
    y: e.clientY,
    yaw,
    pitch,
    moved: false,
  };
};
canvas.onpointermove = (e) => {
  if (drag?.id !== e.pointerId) return;
  const x = e.clientX - drag.x,
    y = e.clientY - drag.y;
  if (Math.hypot(x, y) > 6) drag.moved = true;
  if (drag.moved)
    view(drag.yaw + (x * 250) / canvas.clientWidth, drag.pitch - y * 0.35);
};
canvas.onpointerup = (e) => {
  if (drag?.id !== e.pointerId) return;
  canvas.onpointermove(e);
  if (!drag.moved) pick(e);
  drag = null;
};
canvas.onlostpointercapture = canvas.onpointercancel = (e) => {
  if (drag?.id === e.pointerId) drag = null;
};
canvas.onkeydown = (e) => {
  if (!e.key.startsWith("Arrow")) return;
  e.preventDefault();
  view(
    yaw + (e.key === "ArrowRight" ? 15 : e.key === "ArrowLeft" ? -15 : 0),
    pitch + (e.key === "ArrowUp" ? 8 : e.key === "ArrowDown" ? -8 : 0),
  );
};
document
  .querySelectorAll("[data-y]")
  .forEach((b) => (b.onclick = () => view(Number(b.dataset.y), 0)));
$("#toggle").onclick = () => {
  highlight = !highlight;
  $("#toggle").textContent = highlight ? "看原色" : "看覆盖";
  $("#legend").style.visibility = highlight ? "visible" : "hidden";
  draw();
};
function route() {
  const open = location.hash === "#orbit";
  $("#home").hidden = open;
  $("#orbit").hidden = !open;
  if (open) {
    yaw = pitch = 0;
    resize();
  } else $("dialog").close();
}
$("#source").onclick = $("#enter").onclick = () => (location.hash = "orbit");
$("#back").onclick = () => {
  history.replaceState(null, "", location.pathname);
  route();
};
window.onhashchange = route;
route();
