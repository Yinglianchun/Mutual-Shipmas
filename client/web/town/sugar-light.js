// A single depth-tested batch for reflections, scattered sugar and the glow of the pudding lamps.
// Only the camera can move these glints. Idle scenes do not need a clock.
import * as T from './three.js';
export function sweetLight(scene, renderer, areas, daylight) {
  const pts = [],
    params = [],
    colors = [];
  function put(x, y, z, diameter, kind, tint, shift = 0, power = 1) {
    pts.push(x, y, z);
    colors.push(...tint);
    params.push(diameter, kind, shift, power);
  }
  const butter = [1, 0.787, 0.433],
    pearl = [1, 0.94, 0.765],
    ice = [0.681, 0.88, 1],
    rose = [1, 0.636, 0.689];
  let seed = 3456;
  const random = () => ((seed = Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296;
  for (const [name, , list] of areas) {
    if (name.startsWith('Curtain')) continue;
    for (const [key, x, y, z, ...t] of list) {
      if (key === 'lamp') {
        const scale = t[5];
        put(x, y + 1.61 * scale, z, 1.34 * scale, 1, butter, 0.215 * scale, 0.322);
      } else if (key === 'goldStar') {
        const r = Math.hypot(t[0], t[3], t[6]);
        put(x, y, z, r * 5.3, 1, butter, r * 0.5, 0.188);
        if (x > -0.1 || random() > 0.53)
          put(x - r * 0.41, y + r * 0.29, z, r * 2.9, 2, pearl, r * 0.46, 0.81);
      } else if (key.startsWith('lolly')) {
        put(x, y, z, 3.86, 1, key === 'lolly0' ? rose : ice, 0.29, 0.116);
        put(x - 0.47, y + 0.44, z, 0.58, 2, pearl, 0.27, 0.84);
      }
    }
  }
  for (let i = 0; i < 184; i++) {
    const x = random() * 13.9 - 6.95,
      z = random() * 13.19 - 4.25,
      y = random() * 6.02 + 0.75;
    if (Math.abs(x) < 1.52 && y < 5.86) continue;
    put(x, y, z, 0.05 + random() * 0.126, 0, [pearl, rose, ice][i % 3], 0, 0.44 + random() * 0.65);
  }
  for (const [x, y, z, d] of [
    [-0.943, 4.93, 0.88, 1.43],
    [0.936, 3.87, 1.03, 0.75],
    [0.377, 5.9, 0.391, 0.61],
    [-0.86, 2.922, 0.871, 0.36],
    [0.639, 2.49, 0.803, 0.37],
    [-1.83, 2.51, 5.63, 0.47],
    [-2.93, 3.09, 6.73, 0.65],
    [-2.715, 1.51, 7.67, 0.34],
    [1.68, 1.108, 7.402, 0.41],
    [-1.52, 0.29, 7.674, 0.24],
    [0.96, 0.087, 8.29, 0.167],
    [3.08, 2.181, 7.293, 0.54],
    [1.462, 1.589, 6.023, 0.345],
    [-1.507, 1.954, 3.314, 0.32],
    [-2.51, 0.611, 9.236, 0.29],
    [-1.03, 1.16, 3.53, 0.234],
    [1.144, 0.77, 4.93, 0.228],
    [-0.134, 2.456, 1.069, 0.21],
    [3.42, 1.39, 10.957, 0.36],
    [-4.52, 0.891, 8.6, 0.32],
    [-0.25, 1.11, 15.54, 0.5],
  ])
    put(x, y, z, d, 2, pearl, 0.044, 1.22);
  const g = new T.BufferGeometry();
  g.setAttribute('position', new T.Float32BufferAttribute(pts, 3));
  g.setAttribute('aura', new T.Float32BufferAttribute(params, 4));
  g.setAttribute('hue', new T.Float32BufferAttribute(colors, 3));
  const material = new T.ShaderMaterial({
    transparent: true,
    blending: T.AdditiveBlending,
    depthWrite: false,
    uniforms: { daylight, pixels: { value: 1 } },
    vertexShader: String.raw`
      attribute vec4 aura;
      attribute vec3 hue;
      uniform float pixels,daylight;
      varying vec4 tone;
      varying float typeId;
      void main(){
        vec4 v=modelViewMatrix*vec4(position,1.);
        float d=-v.z;
        v.z+=aura.z;
        gl_Position=projectionMatrix*v;
        float f=pixels*projectionMatrix[1][1]*.5/max(.35,d);
        gl_PointSize=clamp(aura.x*f,2.,490.);
        float shine=.74+.26*sin(dot(normalize(position-cameraPosition),vec3(11.,8.,5.))+position.y*2.);
        float alpha=daylight*daylight*smoothstep(.49,2.2,d)*(1.-smoothstep(15.,26.,d))*aura.w;
        typeId=aura.y;
        tone=vec4(hue,alpha*(aura.y==1.?1.:shine));
      }`,
    fragmentShader: String.raw`
      varying vec4 tone;
      varying float typeId;
      void main(){
        vec2 a=gl_PointCoord*2.-1.;
        float d=dot(a,a);
        if(d>=1.)discard;
        float intensity;
        if(typeId<.5){
          intensity=exp(-d*32.)+.10*exp(-d*4.5);
        } else if(typeId<1.5) {
          intensity=.31*exp(-d*4.5)+.56*exp(-d*16.);
        } else {
          a=abs(mat2(.978,.208,-.208,.978)*a);
          float crossLight=exp(-min(a.x,a.y)*54.)*pow(1.-max(a.x,a.y),2.5);
          intensity=.86*exp(-d*177.)+.23*exp(-d*8.6)+.88*crossLight;
        }
        gl_FragColor=vec4(tone.rgb,intensity*tone.a);
      }`,
  });
  const glow = new T.Points(g, material);
  glow.renderOrder = 5;
  glow.onBeforeRender = () => {
    material.uniforms.pixels.value = renderer.domElement.height;
  };
  scene.add(glow);
  return glow;
}
