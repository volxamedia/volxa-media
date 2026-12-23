// WebGL2 renderer for SKYBREAK: no libraries. Same palettes, fog and glow as the Blender version.
const STYLES = ['neon', 'subway', 'crystal', 'storm', 'jungle', 'coaster', 'volcano', 'mansion', 'clock', 'glitch'];

const COMMON = `#version 300 es
precision highp float; precision highp int;
uniform vec3 uBody,uTop,uTrim,uAcc,uHaz,uFog,uSun,uSunDir,uFill,uEye; uniform float uT; uniform int uStyle;
float h1(vec3 p){p=fract(p*.1031);p+=dot(p,p.zyx+31.32);return fract((p.x+p.y)*p.z);}
vec3 h3(vec3 p){return vec3(h1(p),h1(p+17.1),h1(p+41.7));}
float ns(vec3 p){vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(mix(h1(i),h1(i+vec3(1,0,0)),f.x),mix(h1(i+vec3(0,1,0)),h1(i+vec3(1,1,0)),f.x),f.y),
 mix(mix(h1(i+vec3(0,0,1)),h1(i+vec3(1,0,1)),f.x),mix(h1(i+vec3(0,1,1)),h1(i+vec3(1,1,1)),f.x),f.y),f.z);}
vec3 vor(vec2 p){vec2 i=floor(p),f=fract(p);float a=9.,b=9.;
 for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){vec2 g=vec2(x,y),o=h3(vec3(i+g,3.)).xy;float d=length(g+o-f);if(d<a){b=a;a=d;}else if(d<b)b=d;}
 return vec3(a,b,b-a);}
vec3 enc(vec3 c){return pow(clamp(c,0.,1.),vec3(1./2.2));}
float fogk(float d,float cap){return min(cap,.95*pow(max((d-25.)/230.,0.),.8));}
vec3 lit(vec3 c,vec3 n){return c*(uFill+uSun*max(0.,dot(n,uSunDir)));}
`;
const VS = `
layout(location=0) in vec3 aP; layout(location=1) in vec4 aN;
uniform mat4 uVP,uM; out vec3 vW; out vec3 vN; flat out int vS;
void main(){vec4 w=uM*vec4(aP,1.);vW=w.xyz;vN=mat3(uM)*aN.xyz;vS=int(aN.w+.5);gl_Position=uVP*w;}`;
const FS = `
in vec3 vW; in vec3 vN; flat in int vS; uniform vec4 uOver; uniform int uLava; out vec4 o;
vec2 pat(vec3 n){return abs(n.z)>.6?vW.xy:vec2(abs(n.x)>abs(n.y)?vW.y:vW.x,vW.z);}
vec3 surf(vec3 c,vec3 n,out vec3 glow){glow=vec3(0);vec2 p=pat(n);float m=ns(vW*.7);vec3 lo=c*.55,hi=c*1.35;
 if(uStyle==0||uStyle==1||uStyle==5||uStyle==7){vec2 s=uStyle==0?vec2(2):uStyle==1?vec2(.8,.4):uStyle==5?vec2(1.4):vec2(3.2,.45);
  s*=1.6;float r=floor(p.y/s.y);vec2 q=vec2(p.x/s.x+.5*mod(r,2.),p.y/s.y);vec2 f=fract(q);vec2 e=vec2(.05)/s;
  float g=step(e.x,f.x)*step(e.y,f.y);return mix(lo*.5,mix(lo,hi,h1(vec3(floor(q),2.))*.6+m*.4),g);}
 if(uStyle==2){float d=vor(p*.8).x;return mix(hi,lo,min(1.,d*1.1));}
 if(uStyle==6){vec3 v=vor(p*.55);glow=vec3(1.,.25,.02)*5.*step(v.z,.07);return mix(lo,hi,m);}
 if(uStyle==3||uStyle==8){float w=.5+.5*sin(p.x*9.);vec3 k=mix(hi,lo,w*.3);return mix(k,uStyle==3?vec3(.30,.13,.05):vec3(.10,.25,.20),step(.62,ns(vW*1.1)));}
 if(uStyle==4)return mix(mix(lo,hi,m),vec3(.07,.20,.04),smoothstep(.5,.7,ns(vW*.45)));
 vec3 k=floor(vW*1.6+.01);float r=h1(k);glow=mix(uTrim,uAcc,step(.985,r))*2.*step(.97,r);return mix(lo,hi,r);}
vec3 lava(vec2 p){float a=vor(p*.16+vec2(uT*.02,0.)).z+ns(vec3(p*.12,uT*.08))-.5;float k=clamp(a*2.2,0.,1.);
 return k<.35?mix(vec3(1,.55,.08),vec3(1,.10,0),k/.35)*2.:mix(vec3(1,.10,0)*2.,vec3(.12,.01,0),(k-.35)/.65);}
void main(){vec3 n=normalize(vN),c=vec3(0),g=vec3(0);float a=1.;int s=vS;float d=distance(vW,uEye);
 if(uOver.a>0.){g=uOver.rgb;}
 else if(uLava==1||(s==4&&uStyle==6&&n.z>.9)){g=lava(vW.xy);}
 else if(s==0)c=surf(uBody,n,g);
 else if(s==1||s==9)c=uTop;
 else if(s==2)g=uTrim*3.5; else if(s==3)g=uAcc*4.; else if(s==4)g=uHaz*2.4; else if(s==5)g=vec3(1.,.45,0.)*4.5;
 else if(s==6)c=uBody*.5;
 else if(s==7){c=uBody*.8;float u=vW.x+vW.y;vec2 q=vec2(u/1.9,vW.z/2.6),f=fract(q);float r=h1(vec3(floor(q),7.));
   if(abs(n.z)<.5)g=mix(uTrim,uAcc,step(.85,r))*1.6*step(.62,r)*step(.28,f.x)*step(.38,f.y);}
 else if(s==8)c=surf(uBody*.8+.02,n,g);
 else if(s==10){g=uAcc*1.2;a=.28;} else if(s==11){g=vec3(.70,.30,1.)*1.3;a=.38;}
 else g=mix(uTrim,vec3(1),.5)*2.6;
 float e=max(g.r,max(g.g,g.b));vec3 col=lit(c,n)+min(g,vec3(1.));
 float k=fogk(d,e>0.&&s!=7&&s!=0&&s!=8?.55:.93);
 o=vec4(enc(mix(col,uFog,k)),a<1.?a:clamp(e*.35,0.,1.)*(1.-k));}`;
const SKY_VS = `#version 300 es
out vec2 v; void main(){v=vec2((gl_VertexID<<1)&2,gl_VertexID&2)*2.-1.;gl_Position=vec4(v,.99999,1.);}`;
const SKY_FS = `
in vec2 v; uniform vec3 uR,uU,uL,uLow,uMid,uHigh; uniform vec2 uTan; uniform float uStars; out vec4 o;
void main(){vec3 d=normalize(uL+uR*v.x*uTan.x+uU*v.y*uTan.y);float n=ns(d*4.)*.6+ns(d*9.)*.4;float h=(d.z+(n-.5)*.22)*.5+.5;
 vec3 c=h<.40?uFog:h<.51?mix(uFog,uLow,(h-.40)/.11):h<.68?mix(uLow,uMid,(h-.51)/.17):mix(uMid,uHigh,min(1.,(h-.68)/.30));
 if(uStars>0.&&d.z>.08){vec3 q=d*70.,i=floor(q);vec3 r=h3(i);float s=length(fract(q)-.2-r*.6);if(r.x>.8)c+=smoothstep(.12,.0,s)*r.y*1.3;}
 o=vec4(enc(c),0.);}`;
const RUN_VS = `
layout(location=0) in vec3 aP; layout(location=1) in vec3 aN; layout(location=2) in vec4 aB;
uniform mat4 uVP,uM; uniform vec4 uB[78]; out vec3 vW; out vec3 vN; flat out int vS;
vec3 tr(int b,vec4 p){return vec3(dot(uB[b*3],p),dot(uB[b*3+1],p),dot(uB[b*3+2],p));}
void main(){int a=int(aB.x),b=int(aB.y);vec4 p=vec4(aP,1.),n=vec4(aN,0.);
 vec4 w=uM*vec4(mix(tr(a,p),tr(b,p),aB.z),1.);vW=w.xyz;vN=mat3(uM)*mix(tr(a,n),tr(b,n),aB.z);vS=int(aB.w+.5);gl_Position=uVP*w;}`;
const RUN_FS = `
in vec3 vW; in vec3 vN; flat in int vS; uniform vec3 uJ,uG; uniform float uGhost; out vec4 o;
void main(){if(uGhost>0.){o=vec4(.72,.88,1.,uGhost);return;}
 vec3 n=normalize(vN),v=normalize(uEye-vW);vec3 c=vS==0?vec3(.035,.04,.06):vS==1?uJ:vS==3?vec3(.42,.24,.16):vec3(.85,.87,.92);
 if(vS==2||vS==5){o=vec4(enc(uG*(vS==2?1.6:1.)*(.72+.28*max(0.,dot(n,uSunDir)))+.04),vS==2?.8:.45);return;}
 float rim=pow(1.-max(0.,dot(n,v)),3.);o=vec4(enc(lit(c,n)+c*.10+rim*(uTrim*.16+.03)),0.);}`;
const FX_VS = `#version 300 es
layout(location=0) in vec3 aP; layout(location=1) in vec4 aC; uniform mat4 uVP; out vec4 c; void main(){c=aC;gl_Position=uVP*vec4(aP,1.);}`;
const FX_FS = `#version 300 es
precision mediump float; in vec4 c; out vec4 o; void main(){o=c;}`;
const POST = `#version 300 es
precision highp float; in vec2 v; uniform sampler2D uA,uB; uniform vec2 uD; uniform int uMode; uniform float uK,uT,uAsp; uniform vec3 uC; out vec4 o;
float r1(float x){return fract(sin(x*127.1)*43758.5);}
void main(){vec2 t=v*.5+.5;
 if(uMode==0){vec4 s=vec4(0);for(int i=0;i<4;i++){vec4 q=texture(uA,t+uD*vec2(i%2==0?-1.:1.,i<2?-1.:1.));s+=vec4(q.rgb*q.a,0.);}o=vec4(s.rgb*.25,1.);return;}
 if(uMode==1){vec3 s=texture(uA,t).rgb*.227;float w[4]=float[4](.1945,.1216,.054,.0162);
  for(int i=1;i<5;i++)s+=(texture(uA,t+uD*float(i)*1.35).rgb+texture(uA,t-uD*float(i)*1.35).rgb)*w[i-1];o=vec4(s,1.);return;}
 vec3 c=texture(uA,t).rgb;if(uMode==3)c+=texture(uB,t).rgb*.85;
 if(uK>.02){vec2 p=v*vec2(uAsp,1.);float a=atan(p.y,p.x)*38.,r=length(v);float id=floor(a)+floor(uT*24.)*7.;
  float l=step(.72,r1(id))*smoothstep(.5,.0,abs(fract(a)-.5))*smoothstep(.62+.3*r1(id+3.),1.35,r);c=mix(c,uC,l*uK*.6);}
 o=vec4(c,1.);}`;

export function mat(q, p, s) {                 // quaternion [w,x,y,z], position, scale (number or [x,y,z])
  const [w, x, y, z] = q, a = typeof s === 'number' ? s : s[0], b = typeof s === 'number' ? s : s[1], c = typeof s === 'number' ? s : s[2];
  return new Float32Array([(1 - 2 * (y * y + z * z)) * a, 2 * (x * y + w * z) * a, 2 * (x * z - w * y) * a, 0,
    2 * (x * y - w * z) * b, (1 - 2 * (x * x + z * z)) * b, 2 * (y * z + w * x) * b, 0,
    2 * (x * z + w * y) * c, 2 * (y * z - w * x) * c, (1 - 2 * (x * x + y * y)) * c, 0, p[0], p[1], p[2], 1]);
}

export class Renderer {
  constructor(canvas) {
    const gl = this.gl = canvas.getContext('webgl2', { antialias: true, alpha: false, powerPreference: 'high-performance' });
    if (!gl) throw new Error('This browser has no WebGL 2');
    this.canvas = canvas; this.scale = 1; this.bloom = true; this.progs = {};
    this.pScene = this.prog(COMMON + VS, COMMON + FS); this.pSky = this.prog(SKY_VS, COMMON + SKY_FS);
    this.pRun = this.prog(COMMON + RUN_VS, COMMON + RUN_FS); this.pFx = this.prog(FX_VS, FX_FS); this.pPost = this.prog(SKY_VS, POST);
    this.empty = gl.createVertexArray();
    this.fxBuf = gl.createBuffer(); this.fxVao = gl.createVertexArray(); this.fxData = new Float32Array(7 * 12000); this.fxN = 0;
    gl.bindVertexArray(this.fxVao); gl.bindBuffer(gl.ARRAY_BUFFER, this.fxBuf);
    gl.bufferData(gl.ARRAY_BUFFER, this.fxData.byteLength, gl.DYNAMIC_DRAW);
    gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 3, gl.FLOAT, false, 28, 0);
    gl.enableVertexAttribArray(1); gl.vertexAttribPointer(1, 4, gl.FLOAT, false, 28, 12);
    this.meshes = []; this.targets = null;
  }
  prog(vs, fs) {
    const gl = this.gl, p = gl.createProgram();
    for (const [t, s] of [[gl.VERTEX_SHADER, vs], [gl.FRAGMENT_SHADER, fs]]) {
      const h = gl.createShader(t); gl.shaderSource(h, s); gl.compileShader(h);
      if (!gl.getShaderParameter(h, gl.COMPILE_STATUS) && !gl.isContextLost()) throw new Error(gl.getShaderInfoLog(h));
      gl.attachShader(p, h);
    }
    gl.linkProgram(p);
    if (!gl.getProgramParameter(p, gl.LINK_STATUS) && !gl.isContextLost()) throw new Error(gl.getProgramInfoLog(p));
    const u = {}, n = gl.getProgramParameter(p, gl.ACTIVE_UNIFORMS) || 0;
    for (let i = 0; i < n; i++) { const a = gl.getActiveUniform(p, i).name.replace('[0]', ''); u[a] = gl.getUniformLocation(p, a); }
    return { p, u };
  }
  // polygons -> flat-shaded triangles, grouped in map cells so whole blocks behind the camera are skipped
  mesh(m, cell = 0) {
    const gl = this.gl, cells = new Map(), V = m.v;
    m.f.forEach((f, k) => {
      const s = m.m[k], see = s === 10 || s === 11 ? 1 : 0;
      const key = cell ? Math.floor(V[f[0]][0] / cell) + ',' + Math.floor(V[f[0]][1] / cell) + ',' + see : '' + see;
      let c = cells.get(key); if (!c) cells.set(key, c = { f: [], n: 0, see }); c.f.push(k); c.n += (f.length - 2) * 3;
    });
    let total = 0; for (const c of cells.values()) total += c.n;
    const buf = new ArrayBuffer(total * 16), F = new Float32Array(buf), B = new Int8Array(buf); let i = 0; const parts = [];
    for (const c of cells.values()) {
      const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9], first = i;
      for (const k of c.f) {
        const f = m.f[k], a = V[f[0]], b = V[f[1]], d = V[f[2]];
        let nx = (b[1] - a[1]) * (d[2] - a[2]) - (b[2] - a[2]) * (d[1] - a[1]), ny = (b[2] - a[2]) * (d[0] - a[0]) - (b[0] - a[0]) * (d[2] - a[2]), nz = (b[0] - a[0]) * (d[1] - a[1]) - (b[1] - a[1]) * (d[0] - a[0]);
        const l = Math.hypot(nx, ny, nz) || 1; nx = nx / l * 127; ny = ny / l * 127; nz = nz / l * 127;
        for (let t = 1; t < f.length - 1; t++) for (const j of [f[0], f[t], f[t + 1]]) {
          const p = V[j], o = i * 4, q = i * 16 + 12;
          for (let e = 0; e < 3; e++) { F[o + e] = p[e]; if (p[e] < lo[e]) lo[e] = p[e]; if (p[e] > hi[e]) hi[e] = p[e]; }
          B[q] = nx; B[q + 1] = ny; B[q + 2] = nz; B[q + 3] = m.m[k]; i++;
        }
      }
      parts.push({ first, n: i - first, see: c.see, c: lo.map((v, e) => (v + hi[e]) / 2), r: Math.hypot(...lo.map((v, e) => (hi[e] - v) / 2)) });
    }
    const vao = gl.createVertexArray(), vb = gl.createBuffer(); gl.bindVertexArray(vao); gl.bindBuffer(gl.ARRAY_BUFFER, vb); gl.bufferData(gl.ARRAY_BUFFER, buf, gl.STATIC_DRAW);
    gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 3, gl.FLOAT, false, 16, 0); gl.enableVertexAttribArray(1); gl.vertexAttribPointer(1, 4, gl.BYTE, false, 16, 12);
    const r = { vao, vb, parts, tris: total / 3 }; this.meshes.push(r); return r;
  }
  freeLevel() { const gl = this.gl; for (const m of this.meshes) { gl.deleteVertexArray(m.vao); gl.deleteBuffer(m.vb); } this.meshes = []; }
  runner(d) {
    const gl = this.gl, a = new Float32Array(d.f.length * 3 * 10); let k = 0;
    for (const f of d.f) for (let j = 0; j < 3; j++) { const v = d.v[f[j]]; a.set(v, k); a[k + 9] = f[3]; k += 10; }
    this.runVao = gl.createVertexArray(); this.runN = d.f.length * 3; gl.bindVertexArray(this.runVao);
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, a, gl.STATIC_DRAW);
    [[0, 3, 0], [1, 3, 12], [2, 4, 24]].forEach(([i, n, o]) => { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i, n, gl.FLOAT, false, 40, o); });
  }
  palette(p, style) {
    const low = p.sky[0], avg = (low[0] + low[1] + low[2]) / 3, fill = low.map(c => .35 * c + .65 * (avg + .10)), k = Math.min(1, .36 / Math.max((fill[0] + fill[1] + fill[2]) / 3, .01));
    const cx = Math.cos(.75), sx = Math.sin(.75), cy = Math.cos(.25), sy = Math.sin(.25), x = cx * sy, y = -sx, z = cx * cy, a = .6 + this.sunTurn * .7;
    this.pal = { uBody: p.body, uTop: p.top, uTrim: p.trim, uAcc: p.accent, uHaz: p.hazard, uFog: p.fog, uSun: p.sun.map(c => c * p.power / Math.PI), uFill: fill.map(c => c * k * .9 + .03),
      uSunDir: [x * Math.cos(a) - y * Math.sin(a), x * Math.sin(a) + y * Math.cos(a), z] };
    this.sky = { uLow: p.sky[0], uMid: p.sky[1], uHigh: p.sky[2], uFog: p.fog }; this.stars = p.stars; this.style = STYLES.indexOf(style);
  }
  use(P, cam) {
    const gl = this.gl; gl.useProgram(P.p); const u = P.u;
    for (const k in this.pal) if (u[k]) gl.uniform3fv(u[k], this.pal[k]);
    if (u.uEye) gl.uniform3fv(u.uEye, cam.eye); if (u.uT) gl.uniform1f(u.uT, cam.t % 1000); if (u.uStyle) gl.uniform1i(u.uStyle, this.style); if (u.uVP) gl.uniformMatrix4fv(u.uVP, false, cam.vp);
    return u;
  }
  resize() {
    const c = this.canvas, d = Math.min(devicePixelRatio || 1, 2) * this.scale, w = Math.max(2, Math.round(c.clientWidth * d)), h = Math.max(2, Math.round(c.clientHeight * d));
    if (c.width === w && c.height === h && (this.targets || !this.bloom)) return;
    c.width = w; c.height = h; const gl = this.gl;
    if (this.targets) { for (const t of this.targets.all) { gl.deleteFramebuffer(t.fb); if (t.tex) gl.deleteTexture(t.tex); (t.rb || []).forEach(r => gl.deleteRenderbuffer(r)); } this.targets = null; }
    if (!this.bloom) return;
    const tex = (w, h) => {
      const t = gl.createTexture(), fb = gl.createFramebuffer(); gl.bindTexture(gl.TEXTURE_2D, t); gl.texStorage2D(gl.TEXTURE_2D, 1, gl.RGBA8, w, h);
      for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
      gl.bindFramebuffer(gl.FRAMEBUFFER, fb); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, t, 0); return { fb, tex: t, w, h };
    };
    const fb = gl.createFramebuffer(), col = gl.createRenderbuffer(), dep = gl.createRenderbuffer(), n = Math.min(4, gl.getParameter(gl.MAX_SAMPLES));
    gl.bindFramebuffer(gl.FRAMEBUFFER, fb);
    gl.bindRenderbuffer(gl.RENDERBUFFER, col); gl.renderbufferStorageMultisample(gl.RENDERBUFFER, n, gl.RGBA8, w, h); gl.framebufferRenderbuffer(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.RENDERBUFFER, col);
    gl.bindRenderbuffer(gl.RENDERBUFFER, dep); gl.renderbufferStorageMultisample(gl.RENDERBUFFER, n, gl.DEPTH_COMPONENT24, w, h); gl.framebufferRenderbuffer(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.RENDERBUFFER, dep);
    const ms = { fb, rb: [col, dep], w, h }, full = tex(w, h), qw = Math.max(1, w >> 2), qh = Math.max(1, h >> 2), a = tex(qw, qh), b = tex(qw, qh);
    this.targets = { ms, full, a, b, all: [ms, full, a, b] };
  }
  begin(cam) {
    this.resize(); const gl = this.gl; this.cam = cam;
    gl.bindFramebuffer(gl.FRAMEBUFFER, this.bloom ? this.targets.ms.fb : null); gl.viewport(0, 0, this.canvas.width, this.canvas.height);
    gl.depthMask(true); gl.disable(gl.BLEND); gl.enable(gl.DEPTH_TEST); gl.depthFunc(gl.LEQUAL); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
    this.see = [];
  }
  sees(c, r, far = 520) {
    const k = this.cam, x = c[0] - k.eye[0], y = c[1] - k.eye[1], z = c[2] - k.eye[2], f = x * k.look[0] + y * k.look[1] + z * k.look[2];
    if (f < -r || f > far + r) return false;
    const a = Math.abs(x * k.right[0] + y * k.right[1] + z * k.right[2]), b = Math.abs(x * k.up[0] + y * k.up[1] + z * k.up[2]);
    return a <= Math.max(0, f) * k.tan[0] + r * k.pad[0] && b <= Math.max(0, f) * k.tan[1] + r * k.pad[1];
  }
  // items: {mesh, m: matrix, over: [r,g,b] or null, lava, world: mesh is already in world space}
  scene(items) {
    const gl = this.gl, u = this.use(this.pScene, this.cam);
    for (const pass of [0, 1]) {
      if (pass) { this.skyDraw(); if (!this.see.length) break; this.use(this.pScene, this.cam); gl.enable(gl.BLEND); gl.blendFuncSeparate(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA, gl.ZERO, gl.ONE); gl.depthMask(false); }
      for (const it of pass ? this.see : items) {
        let set = false;
        for (const p of it.mesh.parts) {
          if (it.world && !this.sees(p.c, p.r)) continue;
          if (p.see && !pass) { if (this.see[this.see.length - 1] !== it) this.see.push(it); continue; }
          if (pass && !p.see) continue;
          if (!set) { set = true; gl.bindVertexArray(it.mesh.vao); gl.uniformMatrix4fv(u.uM, false, it.m); gl.uniform4f(u.uOver, ...(it.over || [0, 0, 0]), it.over ? 1 : 0); gl.uniform1i(u.uLava, it.lava ? 1 : 0); }
          gl.drawArrays(gl.TRIANGLES, p.first, p.n);
        }
      }
    }
    gl.disable(gl.BLEND); gl.depthMask(true);
  }
  skyDraw() {
    const gl = this.gl, c = this.cam, u = this.use(this.pSky, c);
    for (const k in this.sky) if (u[k]) gl.uniform3fv(u[k], this.sky[k]);
    gl.uniform3fv(u.uR, c.right); gl.uniform3fv(u.uU, c.up); gl.uniform3fv(u.uL, c.look); gl.uniform2fv(u.uTan, c.tan); gl.uniform1f(u.uStars, this.stars);
    gl.bindVertexArray(this.empty); gl.drawArrays(gl.TRIANGLES, 0, 3);
  }
  body(m, bones, jacket, glow, ghost = 0) {
    const gl = this.gl, u = this.use(this.pRun, this.cam); gl.uniformMatrix4fv(u.uM, false, m); gl.uniform4fv(u.uB, bones);
    gl.uniform3fv(u.uJ, jacket); gl.uniform3fv(u.uG, glow); gl.uniform1f(u.uGhost, ghost);
    if (ghost) { gl.enable(gl.BLEND); gl.blendFuncSeparate(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA, gl.ZERO, gl.ONE); gl.enable(gl.CULL_FACE); }
    gl.bindVertexArray(this.runVao); gl.drawArrays(gl.TRIANGLES, 0, this.runN); gl.disable(gl.BLEND); gl.disable(gl.CULL_FACE);
  }
  tri(a, b, c, k, l = k, m = k) {
    let o = this.fxN * 7; const d = this.fxData; if (o + 21 > d.length) return;
    for (const [p, q] of [[a, k], [b, l], [c, m]]) { d[o++] = p[0]; d[o++] = p[1]; d[o++] = p[2]; d[o++] = q[0]; d[o++] = q[1]; d[o++] = q[2]; d[o++] = q[3]; } this.fxN += 3;
  }
  quad(a, b, c, d, k, l = k, m = k, n = k) { this.tri(a, b, c, k, l, m); this.tri(a, c, d, k, m, n); }
  fxDraw() {
    if (!this.fxN) return; const gl = this.gl, u = this.use(this.pFx, this.cam); gl.bindVertexArray(this.fxVao); gl.bindBuffer(gl.ARRAY_BUFFER, this.fxBuf);
    gl.bufferSubData(gl.ARRAY_BUFFER, 0, this.fxData.subarray(0, this.fxN * 7)); gl.enable(gl.BLEND); gl.blendFuncSeparate(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA, gl.ZERO, gl.ONE); gl.depthMask(false);
    gl.drawArrays(gl.TRIANGLES, 0, this.fxN); gl.disable(gl.BLEND); gl.depthMask(true); this.fxN = 0;
  }
  end(lines, col) {
    if (!this.bloom) return; const gl = this.gl, T = this.targets, { p, u } = this.pPost;
    gl.bindFramebuffer(gl.READ_FRAMEBUFFER, T.ms.fb); gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER, T.full.fb);
    gl.blitFramebuffer(0, 0, T.ms.w, T.ms.h, 0, 0, T.ms.w, T.ms.h, gl.COLOR_BUFFER_BIT, gl.NEAREST);
    gl.disable(gl.DEPTH_TEST); gl.useProgram(p); gl.bindVertexArray(this.empty); gl.uniform1i(u.uA, 0); gl.uniform1i(u.uB, 1);
    const go = (src, dst, mode, dx, dy) => { gl.bindFramebuffer(gl.FRAMEBUFFER, dst ? dst.fb : null); gl.viewport(0, 0, dst ? dst.w : this.canvas.width, dst ? dst.h : this.canvas.height);
      gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, src.tex); gl.uniform1i(u.uMode, mode); gl.uniform2f(u.uD, dx, dy); gl.drawArrays(gl.TRIANGLES, 0, 3); };
    gl.activeTexture(gl.TEXTURE1); gl.bindTexture(gl.TEXTURE_2D, null);
    go(T.full, T.a, 0, 1 / T.full.w, 1 / T.full.h);
    for (const k of [1, 2.2]) { go(T.a, T.b, 1, k / T.a.w, 0); go(T.b, T.a, 1, 0, k / T.a.h); }
    gl.activeTexture(gl.TEXTURE1); gl.bindTexture(gl.TEXTURE_2D, T.a.tex); gl.uniform1f(u.uK, lines); gl.uniform1f(u.uT, this.cam.t % 100); gl.uniform1f(u.uAsp, this.canvas.width / this.canvas.height); gl.uniform3fv(u.uC, col);
    go(T.full, null, 3, 0, 0); gl.activeTexture(gl.TEXTURE1); gl.bindTexture(gl.TEXTURE_2D, null);
  }
}
