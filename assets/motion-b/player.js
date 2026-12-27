'use strict';
const canvas = document.querySelector('canvas');
const urls = new Map(), scripts = new Map();
let player, base, sex, current, requested, closed = false;
let playing, yaw, pitch, zoom, slow;
function fail() {
  if (!closed) Bench.postMessage('failed');
  closeBench();
}
window.addEventListener('error', fail);
window.addEventListener('unhandledrejection', fail);
canvas.addEventListener('webglcontextlost', fail);
window.addEventListener('pagehide', closeBench);

function register(files) {
  if (closed) return;
  for (const [path, encoded] of Object.entries(files)) {
    const raw = atob(encoded), bytes = new Uint8Array(raw.length);
    for (let i = 0; i < raw.length; ++i) bytes[i] = raw.charCodeAt(i);
    const type = path.endsWith('.jpg') ? 'image/jpeg' : 'application/octet-stream';
    urls.set('data/' + path, URL.createObjectURL(new Blob([Motion.unzlibSync(bytes)], {type})));
  }
}
function localURL(path) {
  if (!urls.has(path)) throw Error('Missing local asset');
  return urls.get(path);
}
function loadFile(id) {
  if (!scripts.has(id)) scripts.set(id, new Promise((resolve, reject) => {
    const script = document.createElement('script');
    script.onload = () => { script.remove(); resolve(); };
    script.onerror = reject;
    script.src = id + '.js';
    document.head.append(script);
  }));
  return scripts.get(id);
}
function closeBench() {
  if (closed) return;
  closed = true;
  observer?.disconnect();
  player?.dispose();
  for (const url of urls.values()) URL.revokeObjectURL(url);
  urls.clear();
  scripts.clear();
}

// Use the clip's authored framing, with MotionLab B's three reference views.
const views = {
  'lying-leg-curl': [-1.28, .33, 1],
  'pendulum-squat-v-squat': [.70, .30, .94],
  'hammer-strength-high-row': [-1.10, .23, .86],
  'reverse-pec-deck': [2.32, .24, .89],
  'barbell-bench-press': [1.06, .42, 1.08],
  'barbell-squat': [.86, .16, 1.06],
  'dumbbell-curl': [.75, .14, 1.06],
};
function applyView() {
  if (!current || closed) return;
  const {camera, home} = player;
  const [az, el, factor] = views[current] ??
    [Math.atan2(home.from.x, home.from.z), Math.asin(home.from.y), 1];
  const a = az + yaw, e = Math.max(-1.52, Math.min(1.52, el + pitch));
  camera.position.set(Math.sin(a)*Math.cos(e), Math.sin(e), Math.cos(a)*Math.cos(e))
    .multiplyScalar(home.distance / (zoom * factor)).add(home.target);
  camera.lookAt(home.target);
  player.speed = slow ? .5 : 1;
  if (playing) player.play(); else player.pause();
}
// At 180 degrees the shortest dual-quaternion arc flips hemispheres. Use
// the engine's linear blend only for the mixed chest/arm seam on flagged
// clips. The dedicated hand, wrist and shoulder-press rigs stay unchanged.
function continuousShoulder(skin) {
  if (!skin.clip.header.continuousShoulder) return;
  const chest = skin.joints.findIndex(j => j.name === 'chest');
  let start = 0;
  skin.spans.forEach((count, i) => {
    const end = start + count;
    if (skin.arm[i] && skin.bones.subarray(start, end).includes(chest)) skin.arm[i] = 0;
    start = end;
  });
}
let observer;
function clipFor(degrees) {
  if (!['dumbbell-bench-press','dumbbell-incline-bench-press','barbell-incline-bench-press'].includes(base)) return base;
  const kind = base.split('-')[0];
  if (degrees === 0) return kind + '-bench-press';
  if (degrees === 30) return kind + '-incline-bench-press';
  return kind + '-press-' + degrees;
}
// Serialize angle changes so a slow file cannot replace the last chosen pose.
let loading = false;
async function switchClip() {
  if (loading || closed) return;
  loading = true;
  try {
    while (!closed && current !== requested) {
      const id = requested, [shares, files] = clips[id + '-' + sex];
      await Promise.all(files.map(loadFile));
      if (closed || id !== requested) continue;
      const phase = player.frames ? player.frame / player.frames : 0;
      await player.load(id, sex, shares);
      if (closed) return;
      continuousShoulder(player.loaded.skin);
      player.controls.autoRotate = false;
      current = id;
      player.seek(phase * player.frames);
      applyView();
      player.renderer.render(player.scene, player.camera);
      if (!ready) {
        ready = true;
        Bench.postMessage('ready');
      }
    }
  } catch (_) { fail(); }
  finally { loading = false; }
}
let ready = false;
function updateBench(degrees, play, azimuth, elevation, scale, light, half) {
  playing = play;
  yaw = azimuth;
  pitch = elevation;
  zoom = scale;
  slow = half;
  requested = clipFor(degrees);
  applyView();
  if (current !== requested) switchClip();
}
function startMotion(id, figure, degrees, play, gold) {
  if (closed) return;
  base = id;
  sex = figure;
  player = new Motion.ExercisePlayer(canvas, {data:'data', accent:gold});
  player.controls.enabled = false;
  player.pause();
  // Register after the engine so resize computes home before we restore zoom.
  observer = new ResizeObserver(applyView);
  observer.observe(canvas);
  updateBench(degrees, play, 0, 0, 1, false, false);
}
Bench.postMessage('load');
