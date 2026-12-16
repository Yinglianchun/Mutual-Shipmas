import { sweetLight } from './sugar-light.js';
import * as T from './three.js';
export const $ = (id) => document.getElementById(id);
export const clamp = (x, lo = 0, hi = 1) => Math.max(lo, Math.min(hi, x));
export const ease = (x) => clamp(x) ** 2 * (3 - 2 * clamp(x));
export const V = (...a) => new T.Vector3(...a);
export const mesh = (root, geo, mat, x = 0, y = 0, z = 0) => {
  const obj = new T.Mesh(geo, mat);
  obj.position.set(x, y, z);
  root.add(obj);
  return obj;
};
export const group = (root, x = 0, y = 0, z = 0) => {
  const obj = new T.Group();
  obj.position.set(x, y, z);
  root.add(obj);
  return obj;
};
export const tau = Math.PI * 2;
export const reduced = matchMedia('(prefers-reduced-motion:reduce)');
const zones = new Map();
const daylight = { value: 1 };
// The original street is revealed in depth order, behind the foreground sweets.
const arrivals = {
  'Cocoa lane': [0.68, 1.64, 5.6],
  'Cocoa house': [1, 2.07, 5.4],
  Plaza: [1.28, 2.38, 6.6],
  'Middle terraces': [1.48, 2.68, 9.3],
  'Upper town': [1.82, 3.1, 11.8],
};
export function reveal(t) {
  daylight.value = ease((t - 1.12) / 1.54);
  for (const [name, obj] of zones) {
    if (name.startsWith('Curtain:')) {
      const j = +name.at(-1);
      const u = ease((t - 0.06 - j * 0.08) / (1.05 + 0.09 * j));
      obj.position.set((name[8] === 'L' ? -1 : 1) * (7.5 + 0.71 * j) * u, -0.14 * u, 0);
      obj.visible = u < .999;
    } else if (arrivals[name]) {
      const [begin, end, h] = arrivals[name];
      const u = clamp((t - begin) / (end - begin));
      obj.position.y = -h * (1 - u) ** 3 + .136 * Math.sin(Math.PI * u) * u ** 1.7;
      obj.visible = u > 0;
    }
  }
}
function sunMap(renderer, scene) {
  const size = 2048,
    cam = new T.OrthographicCamera(-17, 17, 18, -16, 0.3, 71);
  cam.position.set(-15, 26, -9);
  cam.lookAt(0, 1.3, 1);
  cam.updateMatrixWorld(true);
  const matrix = new T.Matrix4().multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse);
  const depth = new T.DepthTexture(size, size, T.UnsignedIntType);
  depth.compareFunction = T.LessEqualCompare;
  depth.minFilter = depth.magFilter = T.LinearFilter;
  const target = new T.WebGLRenderTarget(size, size, { depthTexture: depth });
  const material = new T.MeshBasicMaterial({ colorWrite: false, side: T.FrontSide });
  function bake() {
    const sky = scene.background;
    scene.background = null;
    scene.overrideMaterial = material;
    renderer.setRenderTarget(target);
    renderer.render(scene, cam);
    renderer.setRenderTarget(null);
    scene.overrideMaterial = null;
    scene.background = sky;
  }
  return { matrix, depth, bake };
}
function sugarMaterial(light, contact) {
  let seed = 173;
  const noise = new T.DataTexture(
    Uint8Array.from(
      { length: 256 * 256 },
      () => (seed = (Math.imul(seed, 1664525) + 1013904223) | 0) >>> 24,
    ),
    256,
    256,
    T.RedFormat,
  );
  noise.wrapS = noise.wrapT = T.RepeatWrapping;
  noise.generateMipmaps = true;
  noise.minFilter = T.LinearMipmapLinearFilter;
  noise.magFilter = T.LinearFilter;
  noise.needsUpdate = true;
  return new T.ShaderMaterial({
    uniforms: {
      daylight,
      contacts: { value: contact },
      sunDepth: { value: light.depth },
      sunMatrix: { value: light.matrix },
      sugar: { value: noise },
    },
    vertexShader: String.raw`
    attribute vec4 pigment;
    varying vec4 candy;
    varying vec3 p, n, skyCoord;
    uniform mat4 sunMatrix;
    void main(){
     candy=vec4(pigment.rgb*pigment.rgb,pigment.a);
     p=(modelMatrix*vec4(position,1.)).xyz;
     n=normalize(mat3(modelMatrix)*normal);
     vec3 shadowP=position+n*.018;
     skyCoord=(sunMatrix*vec4(shadowP,1.)).xyz*.5+.5;
     gl_Position=projectionMatrix*viewMatrix*vec4(p,1.);
    }`,
    fragmentShader: String.raw`
   uniform highp sampler2DShadow sunDepth;
   uniform sampler2D sugar,contacts;
   uniform float daylight;
   varying vec4 candy;
   varying vec3 p,n,skyCoord;
   float sun(){
    vec3 q=skyCoord;
    if(max(abs(q.x-.5),abs(q.y-.5))>.499)return 1.;
    q.z-=.00017;
    vec2 h=vec2(.00071,0.);
    return .2*(texture(sunDepth,q)+texture(sunDepth,q+h.xyy)+texture(sunDepth,q-h.xyy)+texture(sunDepth,q+h.yxy)+texture(sunDepth,q-h.yxy));
   }
   void main(){
    vec3 N=normalize(n);
    vec3 E=cameraPosition-p;
    float dist=length(E);vec3 V=E/dist;
    float g=candy.a;
    vec3 L=normalize(vec3(-15.,24.7,-10.));
    vec3 H=normalize(V+L);
    vec3 refl=reflect(-V,N);
    float sh=mix(1.,sun(),daylight);
    float sky=N.y*.5+.5;
    float key=max(0.,dot(N,L));
    float ndv=max(0.,dot(N,V));
    float fres=pow(1.-ndv,3.);
    vec3 base=candy.rgb;
    vec2 uv=(p.xz+vec2(.428,.917)*p.y);
    float grain=texture2D(sugar,uv*1.41).r-.5;
    float pores=texture2D(sugar,uv*.311).r-.5;
    base*=1.+(grain*.26+pores*.087)*(1.-.9*g);
    vec3 ambient=mix(vec3(.535,.301,.307),vec3(.614,.686,.996),sky);
    float wrap=clamp((dot(L,N)+.25)*.8,0.,1.);
    vec3 diffuse=ambient+vec3(1.13,.946,.746)*wrap*sh+vec3(.364,.235,.198)*max(dot(N,normalize(vec3(.68,.1,.855))),0.);
    vec3 color=base*diffuse;
    vec2 uvG=(p.xz+vec2(10.,4.))*.05;
    float ground=length(p.xz)<3.01?1.25:abs(p.x)<1.20&&p.z<6.19?.092+1.173*clamp((6.36-p.z)/3.17,0.,1.):.065;
    float occ=texture2D(contacts,uvG).r*(1.-smoothstep(.01,.29,p.y-ground))*(1.-smoothstep(.472,.5,max(abs(uvG.x-.5),abs(uvG.y-.5))));
    color*=1.-vec3(.49,.595,.55)*occ*daylight;
    color*=.96+.056*sky;

    float glaze=smoothstep(.2,.89,g);
    float sheen=pow(max(dot(N,H),0.),mix(28.,165.,glaze));
    float window=smoothstep(.79,.83,refl.y)*smoothstep(-.18,.12,-refl.x)*(.22+.78*smoothstep(.19,.27,refl.z));
    float rim=max(0.,dot(N,normalize(vec3(.45,.7,-.65))));
    color+=vec3(1.,.86,.72)*(sheen*(.052+.71*glaze)*sh+pow(rim,3.)*fres*.20);
    color+=vec3(.82,.94,1.)*(fres*(.023+.159*glaze)*sky+glaze*(.062+.14*fres)*window);
    color+=vec3(1.,.88,.75)*pow(max(0.,dot(refl,normalize(vec3(.84,.53,.32)))),55.)*glaze*.122;
    if(g>.953 && g<.968){
      // The fluted custard reflects the broad shop windows on either side of the street.
      float glint=smoothstep(.08,.44,refl.y)*(1.-smoothstep(.68,.81,refl.y));
      float pane=1.-smoothstep(.072,.17,abs(fract(atan(refl.x,refl.z)*.7958+.17)-.5));
      color+=vec3(.26,.21,.18)*glint*pane*(.56+.44*sh);
    }
    vec3 toShop=p-vec3(3.31,1.55,5.53);
    color+=vec3(1.1,.53,.18)*base*exp(-dot(toShop,toShop)*1.65);
    // Light travels through boiled sweets, but not the crumb or the biscuit bases.
    float boiled=smoothstep(.746,.859,g);
    float back=smoothstep(-.34,.86,dot(-N,L));
    vec3 tint=sqrt(max(base,vec3(.001)));
    color+=boiled*(base*(.186+.38*back)+tint*vec3(.21,.256,.334)*fres);
    color+=vec3(1.,.863,.779)*pow(max(0.,dot(refl,normalize(vec3(-.62,.494,.64)))),33.)*(.027+.48*glaze);
    color+=vec3(.963,.852,1.)*pow(max(0.,dot(refl,normalize(vec3(.61,.689,-.45)))),12.)*glaze*.316;
    color+=vec3(1.,.649,.427)*smoothstep(.24,.96,dot(N,L))*fres*(.37+.39*glaze)*sh;
    // Prism bands are evaluated on the surfaces, not on the camera.
    if(g<.45 && p.y<4. && p.z<14.){
      float wave=texture2D(sugar,uv*.0066).r-.5;
      float h=fract(dot(p,vec3(.72,-.49,-.51))*.412+.098+.036*wave);
      float pool=smoothstep(.086,.238,h)*(1.-smoothstep(.321,.455,h));
      vec3 spectrum=.5+.5*cos(17.*(h-.174)-vec3(0.,2.1,4.15));
      float strength=(.149+.351*(.5+wave))*(1.-smoothstep(1.12,4.,p.y));
      color+=daylight*strength*pool*spectrum*(.31+.69*base);
    }
    if (g>.981 && g<.994) {
      float body=.09+.734*ndv;
      color=mix(vec3(.925,.121,.016),vec3(1.68,.814,.135),body);
      color+=vec3(1.,.81,.38)*(.14*sh*key+.165*fres+.51*sheen);
    } else if(g>.994)color=base*vec3(1.8,1.57,1.26)+vec3(.285,.156,.07);
    float shaft=max(0.,dot(normalize(vec3(-.62,.76,-.36)), -V));
    color+=vec3(1.,.728,.487)*pow(shaft,8.)*daylight*.77;
    color+=vec3(.046,.034,.089)*smoothstep(1.82,7.36,dist)*(1.-sh);
    float fog=smoothstep(10.5,33.,dist);
    color=mix(color,vec3(1.09,.841,1.085),fog*.756);
    if(p.y<1.361 && g<.46)color*=vec3(.965,.91,.924);
    color=1.112*color/(1.+.327*color);
    gl_FragColor=vec4(color,1.);
    #include <colorspace_fragment>
   }`,
  });
}
// A triangle facing away from every corner of the main street also faces away
// from every possible eye position inside it. Keep those indices at the end for
// side streets and the shadow pass. The full, closed mesh stays in one buffer.
const street = new T.Box3(V(-1.52, 1.59, 1.12), V(1.52, 3.13, 13.68));
function sortStreetFaces(points, indices) {
  const lo = street.min,
    hi = street.max;
  const back = new indices.constructor(indices.length);
  let visible = 0,
    hidden = 0;
  for (let i = 0; i < indices.length; i += 3) {
    const a = 3 * indices[i],
      b = 3 * indices[i + 1],
      c = 3 * indices[i + 2];
    const x = points[a],
      y = points[a + 1],
      z = points[a + 2];
    const ux = points[b] - x,
      uy = points[b + 1] - y,
      uz = points[b + 2] - z;
    const vx = points[c] - x,
      vy = points[c + 1] - y,
      vz = points[c + 2] - z;
    const nx = uy * vz - uz * vy,
      ny = uz * vx - ux * vz,
      nz = ux * vy - uy * vx;
    const farthest =
      nx * ((nx > 0 ? hi.x : lo.x) - x) +
      ny * ((ny > 0 ? hi.y : lo.y) - y) +
      nz * ((nz > 0 ? hi.z : lo.z) - z);
    // Allow for rounding on edge-on faces.
    if (farthest < -0.015 * (Math.abs(nx) + Math.abs(ny) + Math.abs(nz))) {
      back[hidden++] = indices[i];
      back[hidden++] = indices[i + 1];
      back[hidden++] = indices[i + 2];
    } else {
      indices[visible++] = indices[i];
      indices[visible++] = indices[i + 1];
      indices[visible++] = indices[i + 2];
    }
  }
  indices.set(back.subarray(0, hidden), visible);
  return visible;
}
export async function town(scene, renderer) {
  const input = await fetch('./town.bin');
  if (!input.ok) throw new Error('Missing town scene');
  const data = await new Response(input.body.pipeThrough(new DecompressionStream('gzip'))).arrayBuffer();
  const length = new DataView(data).getUint32(0, true),
    start = 4 + Math.ceil(length / 4) * 4;
  const {
    parts,
    zones: areas,
    motion,
    nav,
    contact,
  } = JSON.parse(new TextDecoder().decode(new Uint8Array(data, 4, length)));
  const ambient = new T.DataTexture(
    new Uint8Array(data, start + contact, 896 * 896).slice(),
    896,
    896,
    T.RedFormat,
  );
  ambient.minFilter = ambient.magFilter = T.LinearFilter;
  ambient.needsUpdate = true;
  const light = sunMap(renderer, scene),
    candy = sugarMaterial(light, ambient);
  for (let [key, [nv, ni, v, n, c, f, center, scale, w]] of Object.entries(parts)) {
    parts[key] = {
      nv,
      ni,
      xyz: new (w ? Float32Array : Int16Array)(data, start + v, 3 * nv),
      normals: new Int8Array(data, start + n, 3 * nv),
      colors: new Uint8Array(data, start + c, 4 * nv),
      idx: new Uint16Array(data, start + f, ni),
      center,
      scale,
    };
  }
  const chunks = [];
  for (const [zone, id, list] of areas) {
    let nv = 0,
      ni = 0;
    for (let [key] of list) {
      nv += parts[key].nv;
      ni += parts[key].ni;
    }
    const P = new Float32Array(3 * nv),
      N = new Int8Array(3 * nv),
      C = new Uint8Array(4 * nv),
      F = new (nv < 65536 ? Uint16Array : Uint32Array)(ni);
    let u = 0,
      j = 0;
    for (const t of list) {
      let { xyz, normals, colors, idx, nv, ni, center, scale } = parts[t[0]];
      C.set(colors, 4 * u);
      for (let i = 0; i < nv; i++) {
        const k = 3 * i,
          a = k + 3 * u;
        let x = xyz[k] * scale[0] + center[0],
          y = xyz[k + 1] * scale[1] + center[1],
          z = xyz[k + 2] * scale[2] + center[2];
        P[a] = t[1] + t[4] * x + t[5] * y + t[6] * z;
        P[a + 1] = t[2] + t[7] * x + t[8] * y + t[9] * z;
        P[a + 2] = t[3] + t[10] * x + t[11] * y + t[12] * z;
        x = normals[k];
        y = normals[k + 1];
        z = normals[k + 2];
        const b = t[13] * x + t[14] * y + t[15] * z,
          d = t[16] * x + t[17] * y + t[18] * z,
          e = t[19] * x + t[20] * y + t[21] * z;
        const l = 127 / Math.sqrt(b * b + d * d + e * e);
        N[a] = Math.round(l * b);
        N[a + 1] = Math.round(l * d);
        N[a + 2] = Math.round(l * e);
        if (t[22] !== 1 || t[23] !== 1 || t[24] !== 1)
          for (let h = 0; h < 3; h++)
            C[4 * (u + i) + h] = Math.min(255, C[4 * (u + i) + h] * Math.sqrt(t[22 + h]));
      }
      for (let i = 0; i < ni; i++) F[j + i] = idx[i] + u;
      j += ni;
      u += nv;
    }
    const geo = new T.BufferGeometry();
    geo.setAttribute('position', new T.BufferAttribute(P, 3));
    geo.setAttribute('normal', new T.BufferAttribute(N, 3, true));
    geo.setAttribute('pigment', new T.BufferAttribute(C, 4, true));
    geo.setIndex(new T.BufferAttribute(F, 1));
    geo.computeBoundingBox();
    geo.computeBoundingSphere();
    if (!zones.has(zone)) zones.set(zone, group(scene));
    const obj = mesh(zones.get(zone), geo, candy);
    obj.name = id;
    if (zone !== 'Dial' && !zone.startsWith('Curtain:')) {
      obj.userData.streetCount = sortStreetFaces(P, F);
      chunks.push(obj);
    }
  }
  // Tighter box culling for the outlying streets. Nothing is removed from the view.
  const frustum = new T.Frustum(),
    m = new T.Matrix4();
  function cull(camera) {
    frustum.setFromProjectionMatrix(m.multiplyMatrices(camera.projectionMatrix, camera.matrixWorldInverse));
    const main = street.containsPoint(camera.position);
    for (const o of chunks) {
      o.visible = frustum.intersectsBox(o.geometry.boundingBox);
      o.geometry.setDrawRange(0, main ? o.userData.streetCount : Infinity);
    }
  }
  const plaza = zones.get('Plaza');
  const sky = new Image();
  sky.src = './sky.jpg';
  await sky.decode();
  const map = new T.Texture(sky, T.EquirectangularReflectionMapping);
  map.colorSpace = T.SRGBColorSpace;
  map.needsUpdate = true;
  scene.background = map;
  scene.backgroundRotation.y = 0.97;
  scene.backgroundIntensity = 1.27;
  const glow = sweetLight(scene, renderer, areas, daylight);
  function bake() {
    for (const o of chunks) {
      o.visible = true;
      o.geometry.setDrawRange(0, Infinity);
    }
    reveal(3.3);
    glow.visible = false;
    light.bake();
    glow.visible = true;
  }
  const [left, back, step, width, height, navOffset] = nav,
    bits = new Uint8Array(data, start + navOffset, Math.ceil((width * height) / 8)).slice();
  function walkable(x, z) {
    const i = Math.round((x - left) / step),
      j = Math.round((z - back) / step),
      index = j * width + i;
    return i >= 0 && i < width && j >= 0 && j < height && !!(bits[index >> 3] & (1 << (index & 7)));
  }
  return {
    plaza,
    zones,
    cull,
    bake,
    walkable,
    samples: new Int16Array(data, start + motion[0], motion[1]).slice(),
  };
}
