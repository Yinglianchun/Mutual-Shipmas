import * as T from './three.js';
import { RoundedBoxGeometry } from './three.js';
import { V, mesh, group, clamp, ease, tau } from './view.js';
// Contacts share a fixed time step. Only the captive ball on the feed track is kinematic.
const radius = 0.205,
  feed = { x: 0.401, y: 1.785, z: 0.236 };
const holeR = 0.235,
  floor = feed.y + radius + 0.003;
const settled = [
  [0.40488, 1.993, -0.22928, 2.06575, 5.32708, 3.8172, 0],
  [0.00388, 1.993, -0.46528, 5.25032, 4.62983, 6.25735, 1],
  [-0.401, 1.993, -0.236, 6.06986, 3.8972, 1.82614, 4],
  [-0.40488, 1.993, 0.22928, 4.85577, 3.83706, 5.86669, 3],
  [-0.00388, 1.993, 0.46528, 5.19547, 2.80568, 1.56877, 2],
  [0.401, 1.993, 0.236, 6.04809, 1.55819, 3.43938, 5],
  [0.37239, 2.01183, 0.65761, 4.18978, 3.03817, 0.16205, 0],
  [-0.38331, 2.01183, 0.65131, 4.31479, 1.25446, 0.19645, 1],
  [0.24799, 2.31056, 0.00195, 6.16898, 2.45628, 5.83682, 4],
  [0.75571, 2.01183, 0.00631, 5.47997, 0.25612, 0.58295, 3],
  [0.74197, 2.11687, -0.45361, 2.63659, 3.46577, 5.67703, 2],
  [-0.3724, 2.01183, -0.65761, 4.2174, 0.47184, 0.13926, 5],
  [0.38317, 2.01196, -0.65157, 5.4185, 1.13808, 2.81891, 0],
  [-0.4897, 2.43342, 0.40858, 3.9564, 1.17864, 4.1285, 1],
  [0.73513, 2.11657, 0.46406, 0.5101, 2.9381, 5.06192, 4],
  [0.03584, 2.11694, -0.86897, 0.90624, 4.34994, 5.40467, 3],
  [-0.76413, 2.11706, -0.41556, 1.37672, 2.08496, 5.10044, 2],
  [-0.34953, 2.30613, 0.95593, 0.00876, 5.41106, 2.79266, 5],
  [0.24047, 2.33882, 0.42394, 1.0562, 0.01454, 2.23211, 0],
  [0.24957, 2.33978, -0.42003, 1.69902, 2.63975, 5.50166, 1],
  [0.02025, 2.11656, 0.86911, 2.28512, 2.97529, 0.37792, 4],
  [-0.75598, 2.01205, -0.00588, 1.34174, 6.25739, 3.63955, 3],
  [-0.48728, 2.33874, -0.00368, 3.50987, 3.60577, 6.08291, 2],
  [-0.12559, 2.31065, 0.21385, 1.71074, 0.5672, 5.35041, 5],
  [0.27139, 2.40969, 1.04212, 6.09326, 5.64432, 2.5571, 0],
  [0.40121, 2.31771, -0.94332, 0.86144, 5.93045, 1.97288, 1],
  [-0.1234, 2.42858, 0.62008, 4.38876, 5.24226, 1.44731, 4],
  [-0.7699, 2.11657, 0.40377, 2.92476, 3.19412, 0.36586, 3],
  [0.76853, 2.41169, -0.75578, 4.87101, 2.20378, 0.24312, 2],
  [-0.69944, 2.34097, -0.76855, 3.53815, 5.4354, 1.52324, 5],
  [-1.03978, 2.43083, 0.31814, 2.64446, 4.6309, 0.49772, 0],
  [-0.11103, 2.42807, -0.62277, 2.01729, 4.91228, 2.57231, 1],
  [-0.12218, 2.3105, -0.21582, 2.64543, 0.66282, 1.12944, 4],
  [-0.99031, 2.46724, -0.48859, 3.13353, 5.22862, 2.015, 3],
  [0.6011, 2.42545, -0.2009, 4.648, 4.79894, 3.36374, 2],
  [-0.18846, 2.71721, 0.31776, 0.60953, 3.59762, 1.0787, 5],
  [1.00117, 2.31046, 0.198, 5.74426, 3.9948, 1.8424, 0],
  [-0.48031, 2.43071, -0.4165, 4.07133, 5.56386, 4.64711, 1],
  [0.6177, 2.31706, 0.81758, 1.43678, 1.45473, 6.02777, 4],
  [-0.32711, 2.31091, -0.96702, 5.27188, 4.00126, 5.57355, 3],
  [0.5986, 2.43808, 0.22191, 2.81791, 2.6043, 3.24835, 2],
  [0.1633, 2.68186, -0.18665, 3.18121, 3.28744, 5.95222, 5],
  [-0.43052, 2.66748, -0.76347, 5.25964, 5.32455, 0.45037, 0],
  [0.93709, 2.46837, 0.58515, 5.01462, 1.64435, 2.78936, 1],
  [0.04046, 2.46896, -1.1043, 3.5218, 4.03866, 4.40015, 4],
  [0.49276, 2.64188, 0.57715, 4.61482, 2.25445, 2.30857, 3],
  [-1.02617, 2.32606, -0.09146, 1.66688, 5.91498, 1.36718, 2],
  [1.01586, 2.34264, -0.22352, 3.48935, 2.85362, 2.85552, 5],
  [-0.28411, 2.73554, -1.15444, 5.4509, 6.03848, 4.07004, 0],
  [-0.06853, 2.83262, -0.50674, 4.64376, 5.86782, 3.82883, 1],
  [1.17911, 2.72063, -0.12657, 1.52231, 0.24014, 3.88934, 4],
  [-0.26916, 2.68907, -0.09651, 2.57572, 6.26443, 2.34926, 3],
  [0.24267, 2.63926, -0.71882, 5.40843, 2.71149, 2.70558, 2],
  [-0.71942, 2.34707, 0.75484, 3.93863, 5.77206, 1.40047, 5],
  [0.60308, 2.71386, -0.51032, 2.08402, 4.38322, 3.68925, 0],
  [0.39197, 2.704, -1.11545, 5.15764, 4.56818, 0.14401, 1],
  [0.62821, 2.69848, 1.00015, 3.10042, 2.14401, 5.49569, 4],
  [-0.78068, 2.63766, 0.05543, 6.0185, 1.14367, 1.78196, 3],
  [-0.97256, 2.67213, 0.659, 0.71084, 5.01156, 5.88361, 2],
  [0.2733, 2.70846, 0.22093, 5.98348, 4.05113, 2.76447, 5],
  [0.47158, 2.98375, -0.80831, 3.43828, 3.9346, 3.68358, 0],
  [1.14348, 2.69699, 0.29427, 6.09045, 2.95, 2.30911, 1],
  [-0.44355, 2.66806, 0.75821, 5.36133, 4.21485, 0.53545, 4],
  [1.04102, 2.63837, -0.52492, 3.8746, 4.52133, 1.48785, 3],
  [-0.09786, 2.58775, 1.1464, 0.08098, 6.02404, 0.75349, 2],
  [-0.72792, 2.76596, -0.34418, 1.18817, 4.23841, 4.41598, 5],
  [0.76543, 2.80885, -0.13071, 0.18218, 4.8856, 3.58727, 0],
  [-0.65907, 2.82094, 0.41712, 1.03654, 3.1105, 5.48063, 1],
  [0.25943, 2.81261, 1.17308, 6.05883, 5.00623, 0.96808, 4],
  [-0.87321, 2.72502, -0.80372, 3.84933, 5.84776, 3.46481, 3],
  [0.13101, 2.72665, 0.77932, 1.89291, 5.23147, 6.1269, 2],
  [-0.5594, 2.98873, -0.02653, 0.75731, 5.36801, 3.31013, 5],
  [0.74194, 2.82997, 0.29119, 4.21084, 5.91423, 4.90333, 0],
  [-0.44667, 3.02062, -0.53119, 5.46088, 0.10391, 0.7092, 1],
];

const gold = 0xe6a355,
  bright = 0xffcf79,
  ivory = 0xfff3d9,
  enamel = 0xf89393,
  red = 0xbc4357,
  dark = 0x652e39,
  brown = 0x743b32;
const sweets = [0xff818d, 0x99dfc9, 0xf8af69, 0xc599e9, 0xffdb7c, 0x91ceee];
const material = new T.ShaderMaterial({
  vertexShader: String.raw`
  attribute vec4 paint;
  varying vec3 N,P,local;
  varying vec4 coating;
  void main(){
   vec4 point=vec4(position,1.);
   vec3 norm=normal;
   coating=paint;
   local=position;
   #ifdef USE_INSTANCING
    point=instanceMatrix*point;
    norm=mat3(instanceMatrix)*norm;
    coating.rgb*=instanceColor;
   #endif
   P=(modelMatrix*point).xyz;
   N=normalize(mat3(modelMatrix)*norm);
   gl_Position=projectionMatrix*viewMatrix*vec4(P,1.);
  }`,
  fragmentShader: String.raw`
  varying vec3 N,P,local;
  varying vec4 coating;
  void main(){
   vec3 n=normalize(N),v=normalize(cameraPosition-P);
   vec3 l=normalize(vec3(-.63,1.,.68)),r=reflect(-v,n);
   float edge=pow(1.-max(0.,dot(n,v)),3.);
   float metal=coating.w;
   vec3 light=mix(vec3(.36,.195,.188),vec3(.62,.72,.97),.5+.5*n.y);
   light+=vec3(.803,.67,.522)*max(0.,dot(n,l));
   float a=pow(max(0.,dot(n,normalize(l+v))),97.);
   float softbox=smoothstep(.79,.88,dot(r,normalize(vec3(-.82,.67,.31))))*(1.-smoothstep(.38,.51,abs(r.y-.54)));
   float strip=smoothstep(.878,.91,dot(r,normalize(vec3(.77,.39,.54))))*(1.-smoothstep(.071,.093,abs(r.x-.734)));
   float band=smoothstep(.019,.052,r.y)-smoothstep(.14,.175,r.y);
   float skyline=.53+.4*smoothstep(-.22,.16,r.y)+.53*(1.-smoothstep(-.87,-.45,r.y))+.31*band;
   vec3 base=coating.rgb;
   if(metal<.06) {
     // Local space locks the milk ribbon to each rolling bonbon and both open shells.
     float wave=cos(atan(local.x,local.z+1.e-7)*5.+local.y*23.);
     float width=min(.48,.072+.42*fwidth(wave));
     float stripe=smoothstep(.655-width,.655+width,wave)*smoothstep(.009,.037,length(local.xz));
     float seam=1.-smoothstep(.003,.008,abs(local.y));
     base=mix(base,vec3(1.,.907,.781),.66*stripe+.23*seam);
     light+=vec3(.113,.12,.126);
   }
   vec3 color=base*mix(light,vec3(skyline),metal);
   float rt=smoothstep(.0,1.,n.z);
   // Warm reflected light, with a small contact shadow under the raised fittings.
   vec2 panel=abs(P.xy-vec2(0.,2.40))-vec2(.396,.337);
   vec2 bezel=abs(P.xy-vec2(0.,1.79))-vec2(.345,.311);
   float shade=min(length(max(panel,0.)),length(max(bezel,0.)));
   color*=1.-rt*(1.-smoothstep(.782,.792,P.z))*.36*exp(-shade*24.);
   color*=1.-.24*exp(-abs(P.y-2.707)*26.)*(1.-smoothstep(.788,.874,P.z));
   color*=.81+.19*smoothstep(1.348,1.658,P.y);
   if(P.y>3.106)color*=.83+.17*smoothstep(3.11,3.86,P.y);

   color+=vec3(1.,.91,.78)*(a*(.74+metal)+(.12+.81*metal)*(softbox+strip));
   color+=(.09+.30*metal)*edge*vec3(.92,.91,1.);
   color+=pow(max(0.,dot(n,normalize(v+vec3(.47,.36,-.86)))),96.)*.29;
   color=1.145*color/(1.+.29*color);
   gl_FragColor=vec4(color,1.);
   #include <colorspace_fragment>
  }`,
});
const glassMaterial = new T.ShaderMaterial({
  transparent: true,
  depthWrite: false,
  vertexShader: String.raw`
  varying vec3 N,P;
  void main(){P=(modelMatrix*vec4(position,1.)).xyz;N=mat3(modelMatrix)*normal;gl_Position=projectionMatrix*viewMatrix*vec4(P,1.);}
 `,
  fragmentShader: String.raw`
  varying vec3 N,P;
  void main(){
   vec3 n=normalize(N),v=normalize(cameraPosition-P),r=reflect(-v,n);
   float k=clamp(dot(n,v),0.,1.);
   float rim=pow(1.-k,3.9);
   float thin=exp(-pow(abs(k-.166)*43.,2.));
   vec3 R=mat3(viewMatrix)*r;
   float key=dot(R,normalize(vec3(-.69,.65,.34)));
   float sharp=smoothstep(.973,.998,key);
   float streak=smoothstep(.802,.88,key)*(1.-smoothstep(.012,.055,abs(R.y+.3*R.x-.49)));
   float side=smoothstep(.86,.899,dot(R,normalize(vec3(.88,.31,.38))))*(1.-smoothstep(.026,.06,abs(R.x-.802)));
   float shine=.59*sharp+.52*streak+.42*side+.11*smoothstep(.88,.99,key)+.42*thin;
   float arc=exp(-pow(abs(k-.355)*24.,2.))*smoothstep(.23,.57,n.y)*.28;
   shine+=arc;
   vec3 tint=mix(vec3(.67,.889,.99),mix(vec3(.978,.614,.809),vec3(.526,.942,1.),smoothstep(-.42,.48,n.x+n.y*.6)),rim);
   gl_FragColor=vec4(mix(tint,vec3(1.,.999,.965),min(1.,5.*shine)),clamp(.038+rim*.57+shine,.028,.95));
  }`,
});
function rect(w, h, r, ox = 0, oy = 0) {
  const s = new T.Shape(),
    x = ox - w / 2,
    y = oy - h / 2;
  s.moveTo(x + r, y);
  s.lineTo(x + w - r, y);
  s.quadraticCurveTo(x + w, y, x + w, y + r);
  s.lineTo(x + w, y + h - r);
  s.quadraticCurveTo(x + w, y + h, x + w - r, y + h);
  s.lineTo(x + r, y + h);
  s.quadraticCurveTo(x, y + h, x, y + h - r);
  s.lineTo(x, y + r);
  s.quadraticCurveTo(x, y, x + r, y);
  s.closePath();
  return s;
}
function extrude(s, t, b = 0.007) {
  const geo = new T.ExtrudeGeometry(s, {
    depth: t,
    bevelEnabled: b > 0,
    bevelSize: b,
    bevelThickness: b,
    bevelSegments: 3,
    curveSegments: 10,
  });
  return geo.translate(0, 0, -t / 2);
}
const lathe = (points, steps = 72) =>
  new T.LatheGeometry(
    points.map(([r, y]) => new T.Vector2(r, y)),
    steps,
  );
function star(r, depth) {
  const s = new T.Shape();
  for (let i = 0; i < 10; i++) {
    const a = (i * Math.PI) / 5,
      k = r * (i % 2 ? 0.54 : 1);
    s[i ? 'lineTo' : 'moveTo'](k * Math.sin(a), k * Math.cos(a));
  }
  s.closePath();
  return extrude(s, depth, r * 0.049);
}
function batch() {
  const positions = [],
    normals = [],
    paint = [],
    indices = [];
  function put(geo, color, metal, x = 0, y = 0, z = 0, rx = 0, ry = 0, rz = 0) {
    geo.applyMatrix4(new T.Matrix4().makeRotationFromEuler(new T.Euler(rx, ry, rz)));
    geo.translate(x, y, z);
    const base = positions.length / 3;
    const p = geo.attributes.position,
      n = geo.attributes.normal,
      c = new T.Color(color);
    for (let i = 0; i < p.count; i++) {
      positions.push(p.getX(i), p.getY(i), p.getZ(i));
      normals.push(n.getX(i), n.getY(i), n.getZ(i));
      paint.push(c.r, c.g, c.b, metal);
    }
    const idx = geo.index?.array;
    for (let i = 0; i < (idx?.length ?? p.count); i += 3) {
      const a = base + (idx ? idx[i] : i),
        b = base + (idx ? idx[i + 1] : i + 1),
        d = base + (idx ? idx[i + 2] : i + 2);
      const u = 3 * a,
        v = 3 * b,
        w = 3 * d;
      const ax = positions[v] - positions[u],
        ay = positions[v + 1] - positions[u + 1],
        az = positions[v + 2] - positions[u + 2],
        bx = positions[w] - positions[u],
        by = positions[w + 1] - positions[u + 1],
        bz = positions[w + 2] - positions[u + 2];
      if ((ay * bz - az * by) ** 2 + (az * bx - ax * bz) ** 2 + (ax * by - ay * bx) ** 2 > 1e-21)
        indices.push(a, b, d);
    }
    geo.dispose();
  }
  const box = (w, h, d, r, c, m, ...p) => put(new RoundedBoxGeometry(w, h, d, 2, r), c, m, ...p);
  const ring = (r, t, c, m, ...p) => put(new T.TorusGeometry(r, t, 8, 56), c, m, ...p);
  const cylinder = (r, h, c, m, ...p) => put(new T.CylinderGeometry(r, r, h, 48), c, m, ...p);
  function geometry() {
    const geo = new T.BufferGeometry();
    geo.setIndex(indices);
    geo.setAttribute('position', new T.Float32BufferAttribute(positions, 3));
    geo.setAttribute('normal', new T.Float32BufferAttribute(normals, 3));
    geo.setAttribute('paint', new T.Float32BufferAttribute(paint, 4));
    return geo;
  }
  return { put, box, ring, cylinder, geometry, attach: (root) => mesh(root, geometry(), material) };
}
function cabinet(root) {
  const body = batch(),
    handle = batch(),
    door = batch(),
    hub = batch();
  const { box, put, ring, cylinder } = body;
  const flat = Math.PI / 2;
  // The front really is open, from the bezel through to the internal delivery tunnel.
  const face = rect(1.735, 1.26, 0.129, 0, 0.8);
  face.holes.push(rect(0.568, 0.529, 0.054, 0, 0.464));
  put(extrude(face, 0.116, 0.022), ivory, 0.13, 0, 0, 0.702);
  box(1.759, 1.25, 0.134, 0.065, ivory, 0.15, 0, 0.801, -0.697);
  for (let s of [-1, 1]) {
    box(0.122, 1.244, 1.315, 0.058, ivory, 0.13, s * 0.832, 0.801, -0.004);
    box(0.11, 1.151, 1.222, 0.048, enamel, 0.16, s * 0.851, 0.789, -0.012);
    box(0.065, 0.508, 0.568, 0.016, dark, 0.13, s * 0.301, 0.465, 0.444);
    box(0.078, 0.454, 0.369, 0.029, dark, 0.1, s * 0.302, 0.45, 0.071);
  }
  box(0.565, 0.037, 0.88, 0.016, dark, 0.13, 0, 0.179, 0.398);
  box(0.555, 0.043, 0.236, 0.016, dark, 0.12, 0, 0.742, 0.714);
  box(0.691, 0.557, 0.041, 0.014, 0x38252d, 0.09, 0, 0.461, -0.052);
  box(1.925, 0.214, 1.738, 0.101, enamel, 0.27, 0, 0.111, 0);
  box(1.836, 0.042, 1.665, 0.021, gold, 0.88, 0, 0.207, 0);
  function shoulder(width, h, d, r, b, paint, metal, y) {
    const s = rect(width - b * 2, d - b * 2, r);
    const bore = new T.Path();
    bore.absarc(feed.x, -feed.z, 0.234 + b, 0, tau, true);
    s.holes.push(bore);
    put(extrude(s, h - b * 2, b), paint, metal, 0, y, 0, -flat);
  }
  shoulder(1.916, 0.166, 1.713, 0.119, 0.046, enamel, 0.22, 1.472);
  shoulder(1.87, 0.042, 1.67, 0.115, 0.012, bright, 0.82, 1.557);
  shoulder(1.827, 0.105, 1.648, 0.102, 0.025, ivory, 0.19, 1.611);
  // Recess, mail slot, four rivets and a rotating, fluted dial.
  box(0.804, 0.606, 0.057, 0.028, gold, 0.72, 0, 1.084, 0.79);
  box(0.766, 0.568, 0.061, 0.028, enamel, 0.19, 0, 1.084, 0.803);
  for (let x of [-0.322, 0.322])
    for (let y of [0.863, 1.302]) cylinder(0.021, 0.022, bright, 0.92, x, y, 0.842, flat);
  box(0.314, 0.049, 0.018, 0.009, dark, 0.07, 0, 1.322, 0.844);
  cylinder(0.246, 0.065, dark, 0.43, 0, 1.049, 0.848, flat);
  cylinder(0.237, 0.097, gold, 0.77, 0, 1.049, 0.872, flat);
  ring(0.218, 0.022, bright, 0.88, 0, 1.049, 0.921);
  cylinder(0.196, 0.04, red, 0.1, 0, 1.049, 0.924, flat);
  handle.cylinder(0.166, 0.047, ivory, 0.17, 0, 0, 0, flat);
  handle.box(0.362, 0.097, 0.119, 0.043, gold, 0.82, 0, 0, 0.071, 0, 0, 0.32);
  handle.box(0.311, 0.062, 0.067, 0.03, red, 0.2, 0, 0, 0.114, 0, 0, 0.32);
  const knob = group(root, 0, 1.049, 0.958);
  handle.attach(knob);
  const trim = rect(0.669, 0.607, 0.061, 0, 0.465);
  trim.holes.push(rect(0.556, 0.514, 0.052, 0, 0.465));
  put(extrude(trim, 0.097, 0.008), gold, 0.74, 0, 0, 0.831);
  box(0.596, 0.036, 0.201, 0.016, bright, 0.77, 0, 0.209, 0.871);
  cylinder(0.032, 0.579, bright, 0.88, 0, 0.755, 0.908, 0, 0, flat);
  const flap = group(root, 0, 0.755, 0.909);
  door.box(0.525, 0.48, 0.049, 0.024, red, 0.23, 0, -0.275, 0);
  door.box(0.477, 0.428, 0.036, 0.018, enamel, 0.22, 0, -0.277, 0.015);
  // Gold piping on the envelope flap
  for (let sign of [-1, 1]) {
    door.box(0.266, 0.017, 0.013, 0.006, bright, 0.8, 0.105 * sign, -0.225, 0.038, 0, 0, sign * 0.591);
    door.box(0.216, 0.012, 0.014, 0.006, bright, 0.82, 0.126 * sign, -0.374, 0.037, 0, 0, -sign * 0.63);
  }
  door.cylinder(0.063, 0.033, red, 0.23, 0, -0.292, 0.051, flat);
  door.put(star(0.039, 0.006), bright, 0.81, 0, -0.292, 0.071);
  door.attach(flap);
  for (const s of [-1, 1]) {
    put(star(0.087, 0.014), bright, 0.72, s * 0.586, 1.124, 0.793);
    put(star(0.044, 0.012), gold, 0.78, s * 0.702, 0.968, 0.79);
    put(star(0.047, 0.013), gold, 0.73, s * 0.524, 0.806, 0.791);
    cylinder(0.022, 0.016, enamel, 0.18, s * 0.683, 1.244, 0.789, flat);
    cylinder(0.016, 0.016, gold, 0.68, s * 0.536, 0.587, 0.789, flat);
    for (let i = 0; i < 3; i++)
      box(0.14 - i * 0.024, 0.014, 0.018, 0.006, gold, 0.75, s * 0.579, 0.473 - i * 0.052, 0.787);
    put(star(0.153, 0.017), bright, 0.76, s * 0.915, 0.766, 0, 0, s * flat);
  }
  box(0.928, 0.545, 0.053, 0.025, enamel, 0.25, 0, 0.853, -0.762);
  put(star(0.143, 0.01), bright, 0.83, 0, 0.904, -0.801, 0, Math.PI);
  for (let s of [-1, 1])
    for (let i = 0; i < 3; i++)
      box(0.216 - i * 0.035, 0.019, 0.026, 0.009, ivory, 0.47, 0.286 * s, 0.929 - 0.054 * i, -0.794);
  // Annular socket leaves the feed track unobstructed. A bored turntable closes its centre.
  put(
    lathe([
      [0.697, 1.624],
      [0.714, 1.625],
      [0.759, 1.671],
      [0.759, 1.695],
      [0.718, 1.724],
      [0.697, 1.724],
      [0.697, 1.624],
    ]),
    gold,
    0.78,
  );
  const deck = new T.Shape();
  deck.absarc(0, 0, 0.822, 0, tau, false);
  const hole = new T.Path();
  hole.absarc(feed.x, -feed.z, holeR, 0, tau, true);
  deck.holes.push(hole);
  put(
    new T.ExtrudeGeometry(deck, { depth: 0.032, bevelEnabled: false, curveSegments: 56 }),
    ivory,
    0.16,
    0,
    feed.y - 0.032,
    0,
    -flat,
  );
  put(
    lathe(
      [
        [0.221, 1.324],
        [0.23, 1.324],
        [0.23, 1.754],
        [0.221, 1.754],
        [0.221, 1.324],
      ],
      56,
    ),
    dark,
    0.17,
    feed.x,
    0,
    feed.z,
  );
  cylinder(0.028, 2.582, gold, 0.78, 0, 3.062, 0);
  cylinder(0.053, 0.242, bright, 0.81, 0, 4.213, 0);
  hub.cylinder(0.091, 0.028, gold, 0.84, 0, 1.799, 0);
  for (let j = 0; j < 6; j++)
    hub.box(
      0.04,
      0.024,
      0.041,
      0.01,
      bright,
      0.75,
      0.092 * Math.sin((j * tau) / 6),
      1.801,
      0.092 * Math.cos((j * tau) / 6),
      0,
      (j * tau) / 6,
      0,
    );
  const rotor = hub.attach(root);
  // Crown with a rolled edge and small post-office finial
  put(
    lathe([
      [0.001, 4.318],
      [0.504, 4.318],
      [0.544, 4.348],
      [0.548, 4.38],
      [0.51, 4.429],
      [0.412, 4.477],
      [0.22, 4.51],
      [0.001, 4.52],
      [0.001, 4.318],
    ]),
    enamel,
    0.24,
  );
  ring(0.53, 0.027, bright, 0.91, 0, 4.349, 0, flat);
  ring(0.45, 0.011, bright, 0.8, 0, 4.459, 0, flat);
  cylinder(0.104, 0.079, gold, 0.83, 0, 4.53, 0);
  put(star(0.21, 0.062), bright, 0.68, 0, 4.7, 0, 0, 0.2, 0.12);
  const shell = body.attach(root);
  // Two concentric surfaces and turned edges. Inner reflections are kept faint.
  const curve = [];
  for (let j = 0; j <= 48; j++) {
    const a = T.MathUtils.lerp(-1.039, 1.197, j / 48);
    curve.push([1.45 * Math.cos(a), 2.975 + 1.47 * Math.sin(a)]);
  }
  const profile = [
    ...curve,
    ...curve
      .slice()
      .reverse()
      .map(([r, y]) => [r - 0.014, y]),
    curve[0],
  ];
  const glass = mesh(root, lathe(profile, 96), glassMaterial);
  glass.renderOrder = 3;
  const hit = mesh(
    knob,
    new T.SphereGeometry(0.316, 16, 10),
    new T.MeshBasicMaterial({ visible: false }),
    0,
    0,
    0.065,
  );
  const shadowRoot = group(root);
  function shade(y, w, depth, z, opacity) {
    const tex = document.createElement('canvas');
    tex.width = tex.height = 96;
    const ctx = tex.getContext('2d');
    const grad = ctx.createRadialGradient(48, 48, 0, 48, 48, 48);
    grad.addColorStop(0, 'rgba(68,21,24,1)');
    grad.addColorStop(0.62, 'rgba(98,39,36,.53)');
    grad.addColorStop(1, 'rgba(100,41,36,0)');
    ctx.fillStyle = grad;
    ctx.fillRect(0, 0, 96, 96);
    const m = mesh(
      shadowRoot,
      new T.PlaneGeometry(w, depth),
      new T.MeshBasicMaterial({
        map: new T.CanvasTexture(tex),
        transparent: true,
        opacity,
        depthWrite: false,
      }),
      0,
      y,
      z,
    );
    m.rotation.x = -flat;
    return m;
  }
  shade(0.0025, 2.76, 2.56, 0, 0.73);
  const dropShadow = shade(0.01, 0.55, 0.58, 0, 0.74);
  dropShadow.visible = false;
  return { knob, flap, rotor, glass, hit, dropShadow, shadowRoot, shell };
}
function cap(top, segments, rows, closed = false) {
  const b = batch(),
    m = top ? 0xffffff : 0xe1d9d6;
  const pts = [];
  // The closure is a turned bead in the profile, not an intersecting torus.
  for (let j = 0; j <= rows; j++) {
    let a = 0.022 + ((Math.PI / 2 - 0.022) * j) / rows;
    pts.push([radius * Math.cos(a), radius * Math.sin(a) * (top ? 1 : -1)]);
  }
  if (top) pts.unshift([0.199, 0.001], [0.203, 0.002]);
  else {
    pts.unshift([0.199, 0.001], [0.205, 0], [0.206, -0.002]);
    pts.reverse();
  }
  if (closed) {
    if (top) pts.unshift([0, 0.001]);
    else pts.push([0, 0.001]);
  }
  b.put(lathe(pts, segments), m, 0.055);
  return b.geometry();
}
function capsuleGeometry(segments, rows) {
  const a = cap(true, segments, rows),
    b = cap(false, segments, rows);
  const geom = new T.BufferGeometry();
  for (const attr of ['position', 'normal', 'paint']) {
    const p = a.getAttribute(attr),
      q = b.getAttribute(attr);
    geom.setAttribute(attr, new T.Float32BufferAttribute([...p.array, ...q.array], p.itemSize));
  }
  geom.setIndex([...a.index.array, ...b.index.array.map((x) => x + a.attributes.position.count)]);
  a.dispose();
  b.dispose();
  return geom;
}
function dye(g, idx) {
  const p = g.attributes.paint,
    c = new T.Color(sweets[idx]);
  if (!g.userData.original) g.userData.original = p.array.slice();
  const src = g.userData.original;
  for (let i = 0; i < p.count; i++)
    p.setXYZ(i, src[4 * i] * c.r, src[4 * i + 1] * c.g, src[4 * i + 2] * c.b);
  p.needsUpdate = true;
}
export function machine(plaza, samples) {
  const stride = 3 * settled.length,
    frames = 162,
    rate = 45;
  for (let j = stride; j < samples.length; j++) samples[j] += samples[j - stride];
  const root = group(plaza, 0, 1.3445, 0),
    body = cabinet(root),
    { knob, flap, rotor, glass, hit, dropShadow, shadowRoot } = body;
  const swarm = new T.InstancedMesh(capsuleGeometry(22, 6), material, settled.length);
  root.add(swarm);
  swarm.instanceMatrix.setUsage(T.DynamicDrawUsage);
  const egg = mesh(root, capsuleGeometry(44, 13), material);
  egg.visible = false;
  const balls = [],
    cursor = new T.Object3D(),
    axis = V(),
    dyes = sweets.map((c) => new T.Color(c));
  let dial = 0,
    track = null,
    activeTime = 0,
    color = 0,
    progress = 0,
    turn = 0;
  function sync() {
    let count = 0;
    for (const b of balls) {
      if (!b.active) continue;
      cursor.position.set(b.x, b.y, b.z);
      cursor.quaternion.copy(b.q);
      cursor.updateMatrix();
      swarm.setMatrixAt(count, cursor.matrix);
      swarm.setColorAt(count, dyes[b.color]);
      count++;
    }
    if (count !== swarm.count) {
      swarm.count = count;
      swarm.instanceColor.needsUpdate = true;
    }
    swarm.instanceMatrix.needsUpdate = true;
  }
  function refill() {
    balls.length = 0;
    turn = 0;
    activeTime = 0;
    track = null;
    crank(0);
    settled.forEach(([x, y, z, a, b, c, color]) => {
      balls.push({
        x,
        y,
        z,
        color,
        active: true,
        q: new T.Quaternion().setFromEuler(new T.Euler(a, b, c)),
      });
    });
    sync();
    swarm.instanceColor.needsUpdate = true;
    swarm.boundingSphere = new T.Sphere(V(0, 2.975, 0), 1.5);
  }
  refill();
  function crank(t, latched = false) {
    dial = t;
    knob.rotation.z = -2.12 * t;
    if (!latched) rotor.rotation.y = turn - 0.47 * t;
  }
  function start() {
    const b = balls[0];
    track = { b };
    color = b.color;
    dye(egg.geometry, color);
    progress = 0;
    activeTime = 3.6;
    egg.quaternion.copy(b.q);
  }
  function roll(q, dx, dz) {
    const d = Math.hypot(dx, dz);
    if (d > 1e-7) {
      axis.set(dz / d, 0, -dx / d);
      cursor.quaternion.setFromAxisAngle(axis, d / radius);
      q.premultiply(cursor.quaternion);
    }
  }
  function play(time) {
    const frame = clamp(time * rate, 0, frames),
      i = Math.floor(frame),
      mix = frame - i;
    let k = i * stride;
    const delta = i === frames ? 0 : stride;
    const sample = (j) => (samples[j] + (samples[j + delta] - samples[j]) * mix) / 10000;
    for (const b of balls) {
      if (b.active) {
        const x = sample(k),
          z = sample(k + 2);
        roll(b.q, x - b.x, z - b.z);
        b.x = x;
        b.y = sample(k + 1);
        b.z = z;
      }
      k += 3;
    }
    sync();
  }
  function finish() {
    if (activeTime > 0) {
      play(3.6);
      activeTime = 0;
    }
  }
  function update(dt) {
    if (activeTime <= 0) return false;
    const t = (progress = Math.min(3.6, progress + dt));
    let arrived = false;
    play(t);
    if (track) {
      const { b } = track;
      rotor.rotation.y = turn - 0.47 - (tau / 6 - 0.47) * ease(t / 0.87);
      if (t >= 0.87 && b.active) {
        b.active = false;
        egg.visible = true;
        egg.position.set(feed.x, floor, feed.z);
        egg.quaternion.copy(b.q);
        sync();
      }
      if (!b.active) {
        // Follow a centre line through the bore; the door opens before the ball reaches it.
        let x = feed.x,
          y = floor,
          z = feed.z;
        if (t < 1.51) {
          const k = clamp((t - 0.87) / 0.64);
          y = floor - (floor - 0.45) * k * k;
          x = feed.x * (1 - ease((k - 0.677) / 0.222));
          z += 0.136 * ease((k - 0.689) / 0.31);
        } else if (t < 2.18) {
          const k = clamp((t - 1.51) / 0.67);
          x = 0;
          y = 0.45 - 0.01 * k;
          z = 0.372 + 0.99 * k * k;
        } else {
          const k = clamp((t - 2.18) / 0.68);
          x = 0.088 * ease(k);
          z = 1.362 + 0.665 * (1 - (1 - k) ** 2);
          const floorY = radius + 1.224 - 1.3445;
          y =
            k < 0.39
              ? 0.44 - (0.44 - floorY) * (k / 0.39) ** 2
              : floorY + (0.066 * Math.abs(Math.sin((k - 0.39) * Math.PI * 3.28)) * (1 - k)) / 0.61;
        }
        roll(egg.quaternion, x - egg.position.x, z - egg.position.z);
        egg.position.set(x, y, z);
        dropShadow.visible = z > 1.63;
        dropShadow.position.set(x, 1.226 - 1.3445, z);
        dropShadow.material.opacity = 0.67 * ease((z - 1.63) / 0.24);
      }
      flap.rotation.x = -1.492 * ease((t - 1.42) / 0.32) * (1 - ease((t - 2.29) / 0.34));
      if (t >= 2.86) {
        turn -= tau / 6;
        flap.rotation.x = 0;
        crank(0);
        track = null;
        arrived = true;
      }
    }
    if (t >= 3.6) finish();
    return arrived;
  }
  function settle() {
    if (!track) return;
    track.b.active = false;
    turn -= tau / 6;
    track = null;
    crank(0);
    flap.rotation.x = 0;
    egg.visible = true;
    egg.position.set(0.088, radius + 1.224 - 1.3445, 2.027);
    dropShadow.visible = true;
    dropShadow.position.set(0.088, 1.226 - 1.3445, 2.027);
    finish();
  }
  return {
    hit,
    egg,
    knob,
    glass,
    swarm,
    shadowRoot,
    crank,
    start,
    update,
    settle,
    get running() {
      return !!track || activeTime > 0;
    },
    get dial() {
      return dial;
    },
    get time() {
      return progress;
    },
  };
}
