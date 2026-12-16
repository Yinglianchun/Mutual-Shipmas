import * as T from './three.js';
import { $, V, town, reveal, reduced, ease, clamp } from './view.js';
import { machine } from './machine.js';
import { zh, tr, notify } from './controls.js';

const stage = $('stage'),
  pad = $('move-pad'),
  action = $('action'),
  caption = $('action-text');
const loading = $('loading');
const keys = new Set();
const cam = new T.PerspectiveCamera(50, 1, 0.044, 82),
  scene = new T.Scene();
const startingPoint = { x: 0, z: 5.15, yaw: 0, pitch: 0 };
const person = { ...startingPoint, y: 2.2 };
const pointer = new T.Vector2(),
  ray = new T.Raycaster(),
  temp = V();
let world, post, renderer, canvas, gesture;
let state = reduced.matches ? 'idle' : 'waiting',
  arrival = 0,
  dialMotion = null,
  last = 0,
  request = 0;
let dirty = true,
  aim = false,
  angle = 0,
  tilt = 0.18;
const movingKeys = ['ArrowLeft', 'ArrowRight', 'ArrowUp', 'ArrowDown', 'KeyW', 'KeyS', 'KeyA', 'KeyD'];
const active = () => state === 'idle';
const targetPitch = () =>
  0.054 + 0.126 * ease((12.7 - person.z) / 5.86) - 0.4 * ease((5.12 - person.z) / 2.7);
const eyeHeight = () =>
  1.73 + 0.42 * ease((person.z - 8.6) / 4.56) + 1.146 * clamp((6.18 - person.z) / 3.17);
const arc = (a) => Math.atan2(Math.sin(a), Math.cos(a));
const isFront = () =>
  person.z > 1.47 && Math.abs(person.x) < 1.32 && Math.hypot(person.x, person.z - 1) < 6.75;
function kick(change = true) {
  if (change) dirty = true;
  if (!request && !document.hidden) request = requestAnimationFrame(tick);
}
function setView() {
  cam.position.set(person.x, person.y, person.z);
  cam.rotation.set(tilt, -angle, 0, 'YXZ');
  cam.updateMatrixWorld();
  if (active() || arrival >= 3.1 || reduced.matches) world.cull(cam);
}
function size() {
  const w = stage.clientWidth,
    h = stage.clientHeight;
  if (!w || !h) return;
  renderer.setPixelRatio(Math.min(devicePixelRatio || 1, 1.65, Math.sqrt(3400000 / (w * h))));
  renderer.setSize(w, h, false);
  cam.aspect = w / h;
  cam.fov = clamp(75 / cam.aspect, 70, 75);
  cam.updateProjectionMatrix();
  kick();
}
function project(obj) {
  return obj.getWorldPosition(temp).project(cam);
}
function inView(obj, margin = 1) {
  const p = project(obj);
  return p.z > 0 && p.z < 1 && Math.abs(p.x) < margin && Math.abs(p.y) < margin;
}
function canTurn() {
  return state === 'idle' && isFront() && inView(post.hit, 1.02);
}
function hint() {
  const holding = gesture?.kind === 'knob';
  const text = holding
    ? gesture.ready
      ? tr('Let go!', '松手吧！')
      : tr('A little further…', '再向右拧一点…')
    : tr('Turn right, then let go', '向右拧到底，再松手');
  if (caption.textContent !== text) caption.textContent = text;
  action.hidden = !canTurn();
  action.disabled = !!holding;
  $('return').hidden = !active() || canTurn();
  $('walk').hidden = !active();
  if (!active()) pad.hidden = true;
}
function home() {
  if (!active()) return;
  release();
  Object.assign(person, startingPoint);
  person.y = eyeHeight();
  angle = 0;
  tilt = targetPitch();
  kick();
}
function move(forward, side = 0) {
  if (!active() || (!forward && !side)) return;
  const p = person,
    a = p.yaw;
  const dx = Math.sin(a) * forward + Math.cos(a) * side,
    dz = -Math.cos(a) * forward + Math.sin(a) * side;
  const n = Math.max(1, Math.ceil(Math.hypot(dx, dz) / 0.022));
  let x = p.x,
    z = p.z;
  for (let i = 0; i < n; i++) {
    const x1 = x + dx / n,
      z1 = z + dz / n;
    if (world.walkable(x1, z1)) {
      x = x1;
      z = z1;
    } else if (world.walkable(x1, z)) x = x1;
    else if (world.walkable(x, z1)) z = z1;
  }
  const d = Math.hypot(x - p.x, z - p.z);
  if (d > 1e-7) {
    p.x = x;
    p.z = z;
    dirty = true;
  }
}
function approach(seconds) {
  // Let the houses rise before travelling down the path to the original handle position.
  reveal(seconds);
  const u = ease((seconds - 2.75) / 2.45);
  person.z = T.MathUtils.lerp(13.16, startingPoint.z, u);
  person.y = 2.15 - .42 * Math.sin(Math.PI * u) ** 2 + (eyeHeight() - 2.15) * u;
  tilt = T.MathUtils.lerp(.054, targetPitch(), u);
  if (u === 1) state = 'idle';
  dirty = true;
}
function travel(dt) {
  if (gesture?.kind === 'knob') return;
  const turn = +keys.has('ArrowRight') - keys.has('ArrowLeft');
  if (turn) {
    person.yaw += turn * dt * 1.53;
    dirty = true;
  }
  const fw = +(keys.has('ArrowUp') || keys.has('KeyW')) - +(keys.has('ArrowDown') || keys.has('KeyS'));
  const side = +keys.has('KeyD') - keys.has('KeyA');
  if (fw || side) move(fw * dt * 2.35, side * dt * 1.85);
  const target = eyeHeight();
  if (Math.abs(target - person.y) > 0.0003) {
    person.y += reduced.matches ? target - person.y : (target - person.y) * (1 - Math.exp(-dt * 14));
    dirty = true;
  }
  let a = person.yaw,
    b = clamp(targetPitch() + person.pitch, -1.28, 1.03);
  if (aim) {
    const u = state === 'open' ? 1 : ease((post.time - 1.35) / 1.11);
    const centerZ = 0.95 + 1.077 * u;
    const y = 2.38 - 0.945 * u;
    const horizontal = Math.hypot(0.088 * u - person.x, person.z - centerZ);
    const focus = Math.atan2(y - person.y, horizontal);
    const goal = focus + (1 - u) * 0.045 + u * Math.min(0.126, horizontal * 0.064);
    a = Math.atan2(0.088 * u - person.x, person.z - centerZ);
    b = clamp(goal, -1.38, 0.32);
  }
  const blend = aim && !reduced.matches ? 1 - Math.exp(-dt * 9.9) : 1;
  if (Math.abs(arc(a - angle)) > 0.0001 || Math.abs(b - tilt) > 0.0001) {
    angle += arc(a - angle) * blend;
    tilt += (b - tilt) * blend;
    dirty = true;
  }
}
// A complete stroke catches the ratchet. Only releasing it can start a draw.
function releaseKnob(ready, speed = 0) {
  if (ready) {
    keys.clear();
    state = 'returning';
  }
  if (reduced.matches || Math.abs(post.dial) < 0.0001) {
    dialMotion = null;
    post.crank(0, ready);
    if (ready) dispense();
  } else {
    dialMotion = { from: post.dial, t: 0, speed: ready ? 0 : clamp(speed, -7, 0) };
  }
  kick();
}
function spin() {
  if (!canTurn() || gesture?.kind === 'knob') return;
  if (reduced.matches) {
    releaseKnob(true);
  } else {
    keys.clear();
    state = 'winding';
    dialMotion = { from: post.dial, t: 0 };
  }
  kick();
}
function animateKnob(dt) {
  const m = dialMotion;
  m.t += dt;
  if (state === 'winding') {
    const u = m.t / 0.18;
    post.crank(m.from + (1 - m.from) * ease(u));
    if (u >= 1) releaseKnob(true);
    return;
  }
  // Damped return, with one small overshoot. The ratchet keeps the feeder in place.
  const t = m.t,
    ready = state === 'returning';
  if (t >= (ready ? 0.289 : 0.234) || reduced.matches) {
    dialMotion = null;
    post.crank(0, ready);
    if (ready) dispense();
    return;
  }
  const angle =
    Math.exp(-22 * t) * (m.from * Math.cos(23 * t) + ((22 * m.from + m.speed) / 23) * Math.sin(23 * t));
  post.crank(angle, ready);
}
function dispense() {
  state = 'rolling';
  aim = true;
  post.start();
  if (reduced.matches) {
    post.settle();
    state = 'open';
    travel(0);
  }
}
function tick(ms) {
  request = 0;
  if (state === 'arriving') {
    arrival = reduced.matches ? 5.2 : arrival + (last ? Math.min(.3, (ms - last) / 1000) : 0);
    approach(arrival);
  }
  const dt = last ? clamp((ms - last) / 1000, 0, 0.065) : 1 / 120;
  last = ms;
  if (dialMotion) {
    animateKnob(dt);
    dirty = true;
  } else if (post.running) {
    if (post.update(dt)) state = 'open';
    dirty = true;
  }
  if (state !== 'waiting' && state !== 'arriving') travel(dt);
  if (dirty && !renderer.getContext().isContextLost()) {
    setView();
    renderer.render(scene, cam);
    hint();
    dirty = false;
    if (state === 'open') {
      state = 'landed';
      requestAnimationFrame(() => notify('draw'));
    }
  }
  const cameraMoving =
    gesture?.kind !== 'knob' &&
    (Math.abs(eyeHeight() - person.y) > 0.0003 ||
      (aim &&
        state === 'landed' &&
        Math.abs(arc(Math.atan2(0.088 - person.x, person.z - 2.027) - angle)) > 0.0002));
  if (state === 'arriving' || post.running || dialMotion || keys.size || cameraMoving) kick(false);
  else last = 0;
}
function target(e) {
  if (!canTurn()) return '';
  pointer.set((e.clientX / innerWidth) * 2 - 1, 1 - (e.clientY / innerHeight) * 2);
  ray.setFromCamera(pointer, cam);
  if (ray.intersectObject(post.hit, false).length) return 'knob';
  const p = project(post.hit);
  return Math.hypot(((pointer.x - p.x) * innerWidth) / 2, ((pointer.y - p.y) * innerHeight) / 2) < 24
    ? 'knob'
    : '';
}
function release() {
  keys.clear();
  if (gesture?.kind === 'knob' && active()) releaseKnob(false);
  gesture = null;
  canvas.classList.remove('drag');
}
function input() {
  canvas.tabIndex = 0;
  canvas.setAttribute('role', 'application');
  canvas.setAttribute(
    'aria-label',
    tr(
      'Drag to look around. Arrow keys to move. Turn the handle to the right and release, or press E.',
      '拖动环顾，方向键移动。向右拧到底再松手，或按 E 键。',
    ),
  );
  action.onclick = () => {
    spin();
    canvas.focus({ preventScroll: true });
  };
  $('walk').onclick = () => {
    pad.hidden = !pad.hidden;
    $('walk').setAttribute('aria-expanded', String(!pad.hidden));
  };
  $('walk').setAttribute('aria-label', tr('Walk around town', '在小镇散步'));
  $('return').textContent = tr('Back to the machine', '回到扭蛋机前');
  $('return').onclick = home;
  const labels = zh ? ['前进', '左转', '后退', '右转'] : ['Forward', 'Turn left', 'Back', 'Turn right'];
  Array.from(pad.children).forEach((button, i) => button.setAttribute('aria-label', labels[i]));
  window.addEventListener('keydown', (e) => {
    if (!active() || e.ctrlKey || e.metaKey || e.altKey || e.target.tagName === 'BUTTON') return;
    const k = e.code;
    if (movingKeys.includes(k)) {
      e.preventDefault();
      keys.add(k);
      kick();
      return;
    }
    if (e.repeat) return;
    if (k === 'PageUp' || k === 'PageDown') {
      e.preventDefault();
      kick();
      person.pitch = clamp(person.pitch + (k === 'PageUp' ? 0.145 : -0.145), -1.12, 0.93);
    }
    if (k === 'Enter' || k === 'Space' || k === 'KeyE') {
      e.preventDefault();
      spin();
    }
  });
  window.addEventListener('keyup', (e) => keys.delete(e.code));
  window.addEventListener('blur', release);
  document.addEventListener('visibilitychange', () => {
    if (document.hidden) {
      release();
      cancelAnimationFrame(request);
      request = 0;
      last = 0;
    } else kick();
  });
  for (const btn of pad.children) {
    const k = btn.dataset.code;
    btn.onpointerdown = (e) => {
      if (!active()) return;
      e.preventDefault();
      btn.setPointerCapture(e.pointerId);
      keys.add(k);
      kick();
    };
    btn.onpointerup = btn.onpointercancel = btn.onlostpointercapture = () => keys.delete(k);
    btn.onclick = (e) => {
      if (e.detail === 0 && active()) {
        if (k === 'ArrowUp' || k === 'ArrowDown') move(k === 'ArrowUp' ? 0.29 : -0.29);
        else {
          person.yaw += k === 'ArrowLeft' ? -0.179 : 0.179;
        }
        kick();
      }
    };
  }
  canvas.addEventListener(
    'wheel',
    (e) => {
      if (e.ctrlKey || e.metaKey || !active() || gesture?.kind === 'knob') return;
      e.preventDefault();
      move(clamp(e.deltaY * (e.deltaMode === 1 ? 0.095 : e.deltaMode === 2 ? 1 : 0.006), -1, 1));
      kick();
    },
    { passive: false },
  );
  canvas.onpointerdown = (e) => {
    if (!active() || gesture || e.button !== 0) return;
    const kind = target(e);
    gesture = {
      kind,
      id: e.pointerId,
      x: e.clientX,
      y: e.clientY,
      px: e.clientX,
      py: e.clientY,
      touch: e.pointerType !== 'mouse',
      ready: false,
    };
    if (kind === 'knob') {
      // Catch an incomplete return at its current angle, even on a quick re-grab.
      dialMotion = null;
      gesture.from = post.dial;
      gesture.at = e.timeStamp;
      gesture.speed = 0;
      const depth = Math.max(0.5, post.hit.getWorldPosition(temp).distanceTo(cam.position));
      gesture.stroke = clamp((0.109 * innerHeight) / (depth * Math.tan((cam.fov * Math.PI) / 360)), 32, 56);
      kick();
    }
    canvas.classList.add('drag');
    canvas.setPointerCapture(e.pointerId);
  };
  function dragKnob(e, g) {
    if (state !== 'idle') return;
    const dx = e.clientX - g.x,
      dy = e.clientY - g.y;
    if (!g.ready && Math.abs(dy) > Math.max(22, Math.abs(dx) * 1.7)) return;
    const u = clamp(g.from + dx / g.stroke);
    // A little slack at the stop lets a thumb lift without accidentally cancelling.
    g.ready = u >= 1 || (g.ready && u >= 0.82);
    const amount = g.ready ? 1 : u;
    const elapsed = e.timeStamp - g.at;
    if (elapsed > 0 && (g.px !== e.clientX || elapsed > 60)) {
      g.speed = ((amount - post.dial) * 1000) / elapsed;
      g.at = e.timeStamp;
      g.px = e.clientX;
    }
    post.crank(amount);
    kick();
  }
  canvas.onpointermove = (e) => {
    const g = gesture;
    if (!g) {
      const kind = target(e);
      canvas.style.cursor = kind === 'knob' ? 'grab' : '';
      return;
    }
    if (g.id !== e.pointerId || !active()) return;
    if (g.kind === 'knob') {
      dragKnob(e, g);
      return;
    }
    const dx = e.clientX - g.px,
      dy = e.clientY - g.py;
    const x = e.clientX - g.x,
      y = e.clientY - g.y;
    if (!g.mode && Math.hypot(x, y) < 5) return;
    if (!g.mode) g.mode = g.touch && Math.abs(y) > Math.abs(x) * 1.12 ? 'walk' : 'look';
    if (g.mode === 'walk') move(clamp(-dy * 0.023, -0.46, 0.46));
    else {
      person.yaw -= dx * 0.0045;
      person.pitch = clamp(person.pitch + dy * 0.0034, -1.11, 0.92);
    }
    g.px = e.clientX;
    g.py = e.clientY;
    kick();
  };
  function up(e, valid) {
    const g = gesture;
    if (!g || e.pointerId !== g.id) return;
    gesture = null;
    canvas.classList.remove('drag');
    if (g.kind === 'knob') {
      if (valid) dragKnob(e, g);
      if (state === 'idle') releaseKnob(valid && g.ready, g.speed);
    }
    kick();
  }
  canvas.onpointerup = (e) => up(e, true);
  canvas.onlostpointercapture = canvas.onpointercancel = (e) => up(e, false);
}
async function boot() {
  renderer = new T.WebGLRenderer({ antialias: true, alpha: false });
  canvas = renderer.domElement;
  stage.prepend(canvas);
  world = await town(scene, renderer);
  post = machine(world.plaza, world.samples);
  post.knob.add(world.zones.get('Dial'));
  delete world.samples;
  const omitted = [post.hit, post.glass, post.swarm, post.shadowRoot];
  function shadows() {
    for (const o of omitted) o.visible = false;
    world.bake();
    for (const o of omitted) o.visible = true;
  }
  shadows();
  size();
  canvas.addEventListener('webglcontextlost', (e) => {
    e.preventDefault();
    $('loading').hidden = false;
    $('loading').querySelector('span').textContent = tr('Restoring the scene…', '画面暂停了，正在恢复…');
  });
  canvas.addEventListener('webglcontextrestored', () => {
    shadows();
    if (state === 'arriving' || state === 'waiting') approach(arrival);
    $('loading').hidden = true;
    last = 0;
    kick();
  });
  // A fresh iframe is used for each visit. Give the GPU back its context on exit.
  window.addEventListener('pagehide', (event) => {
    if (event.persisted) return;
    cancelAnimationFrame(request);
    renderer.dispose();
    renderer.forceContextLoss();
  });
  new ResizeObserver(size).observe(stage);
  input();
  if (state === 'waiting') approach(0);
  person.y = eyeHeight();
  tilt = targetPitch();
  setView();
  renderer.render(scene, cam);
  hint();
  loading.hidden = true;
  function enter() {
    if (state !== 'waiting') return;
    state = 'arriving';
    last = 0;
    kick();
  }
  // The parent finishes the frosted transition after the first 3D frame is ready.
  const guided = new URLSearchParams(location.search).has('guided') && parent !== window;
  if (guided) window.addEventListener('message', (event) => {
    if (event.origin === location.origin && event.source === parent && event.data === 'mutual-town:enter') enter();
  });
  requestAnimationFrame(() => {
    notify('ready');
    if (!guided) enter();
  });
  kick();
}
boot().catch((e) => {
  console.error(e);
  loading.hidden = false;
  loading.querySelector('span').textContent = tr(
    '3D unavailable. Use the quick draw instead.',
    '暂时无法打开 3D 小镇，可以使用快速抽取。',
  );
  notify('error');
});
