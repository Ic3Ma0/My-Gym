"use strict";
const $ = (s) => document.querySelector(s);
const canvas = $("canvas"),
  gl = canvas.getContext("webgl2", { antialias: true, alpha: true });
const vs = `#version 300 es
layout(location=0) in vec3 position;
layout(location=1) in vec3 normal;
layout(location=2) in vec2 tones;
uniform bool lightMode;
out float tone;
uniform vec4 camera;
uniform vec2 pan;
out vec3 p,n;
vec3 rotate(vec3 v){
 float c=cos(camera.x),s=sin(camera.x);
 vec3 t=vec3(c*v.x+s*v.z,v.y,c*v.z-s*v.x);
 c=cos(camera.y);s=sin(camera.y);
 return vec3(t.x,c*t.y-s*t.z,c*t.z+s*t.y);
}
void main(){
 tone=(lightMode ? tones.x : tones.y)/30000.;
 p=position/30000.;
 n=rotate(normal/30000.);
 vec3 v=rotate(p-vec3(0,.5,.025));
 gl_Position=vec4(v.xy*camera.zw+pan,-v.z,1.);
}`;
const fs = `#version 300 es
precision highp float;
in vec3 p,n;
in float tone;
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
     // Taper the lower border toward the anterior shoulder.
     float top=.795-.08*x-2.9*sq(x-.047);
     float base=.716+.007*exp(-sq(x/.018))+.030*smoothstep(.035,.108,x);
     d=rounded(band(y,base,top),band(x,.0017,rounded(.099-17.*sq(y-.761),armLine-.0005,.008)),.013);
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
 }else if(y>.088 && z<.005){
   id=10;
   d=min(band(y,.123,.268),.033-abs(x-.074)-2.2*sq(y-.206));
 }
 if(picking==1){frag=vec4(d>-.012?float(id)/255.:0.,0,0,1);return;}
 vec3 N=normalize(n);
 float key=dot(N,normalize(vec3(-.58,.81,.58)));
 float sky=dot(N,normalize(vec3(.54,.77,-.48)));
 float rim=pow(1.-abs(N.z),3.);
 float light=.55+.36*smoothstep(-.53,.95,key)+.19*max(0.,sky)+.13*rim;
 light+=.065*pow(max(0.,dot(N,normalize(vec3(-.34,.46,.82)))),12.);
 vec3 color=vec3(1.,1.006,1.02)*tone*light;
 int t=tier[id];
 if(t>0){
   vec3 gold=t==3?vec3(1.,.89,.67):t==2?vec3(.96,.73,.37):vec3(.79,.52,.25);
   color=mix(color,gold*min(1.05,.11+light),smoothstep(-.001,.003,d));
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
  const raw = atob(encoded);
  const bytes = new Uint8Array(raw.length);
  for (let i=0; i<raw.length; i++) bytes[i]=raw.charCodeAt(i);
  gl.bindBuffer(type, gl.createBuffer());
  gl.bufferData(type, bytes, gl.STATIC_DRAW);
  return bytes.length / 4;
}
buffer(gl.ARRAY_BUFFER, vertices);
const count = buffer(gl.ELEMENT_ARRAY_BUFFER, indices);
for (let i = 0; i < 2; i++) {
  gl.enableVertexAttribArray(i);
  gl.vertexAttribPointer(i, 3, gl.SHORT, false, 16, i * 6);
}
gl.enableVertexAttribArray(2);
gl.vertexAttribPointer(2, 2, gl.SHORT, false, 16, 12);
gl.enable(gl.DEPTH_TEST);
gl.disable(gl.DITHER);
const uniform = (k) => gl.getUniformLocation(program, k);
const camera = uniform("camera"),
  picking = uniform("picking"),
  tier = uniform("tier[0]");
const pan = uniform("pan");
let frame = 0;
function draw(pick) {
  gl.clearColor(...(pick ? [0,0,0,1] : [0,0,0,0]));
  gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
  gl.uniform1i(picking, Number(pick));
  gl.drawElements(gl.TRIANGLES, count, gl.UNSIGNED_INT, 0);
}
function view(yaw, pitch, zoom, dx, dy) {
  const w = canvas.width, h = canvas.height;
  const scale = zoom * Math.min(1.84, (4.6 * w) / h);
  gl.uniform4f(camera, yaw, pitch, scale * h / w, scale);
  gl.uniform2f(pan, 2 * dx, -2 * dy);
  if (!frame) frame = requestAnimationFrame(() => {
    frame = 0;
    draw(false);
  });
}
function pick(x, y) {
  const pixel = new Uint8Array(4);
  draw(true);
  gl.readPixels(Math.floor(x * canvas.width),
    canvas.height - 1 - Math.floor(y * canvas.height),
    1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
  draw(false);
  if (pixel[0]) Orbit.postMessage(String(pixel[0]));
}
function coverage(tiers) {
  gl.uniform1iv(tier,tiers);
  draw(false);
}
function appearance(light) {
  gl.uniform1i(uniform("lightMode"), Number(light));
  draw(false);
}
function start(tiers, angle, light) {
  gl.uniform1i(uniform("lightMode"), Number(light));
  gl.uniform1iv(tier, tiers);
  view(angle, 0, 1, 0, 0);
}
new ResizeObserver(() => {
  if (!canvas.clientWidth || !canvas.clientHeight) return;
  const ratio = Math.min(devicePixelRatio, 3);
  canvas.width = canvas.clientWidth * ratio;
  canvas.height = canvas.clientHeight * ratio;
  gl.viewport(0, 0, canvas.width, canvas.height);
  Orbit.postMessage("ready");
}).observe(canvas);
