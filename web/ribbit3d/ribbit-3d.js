// Orbe 3D de Ribbit (Three.js + ribbit.glb con Draco), reutilizable en la web y en el asistente local.
import {
  WebGLRenderer,
  Scene,
  PerspectiveCamera,
  ShaderMaterial,
  MeshPhysicalMaterial,
  AmbientLight,
  DirectionalLight,
  Color,
  Vector2,
  Vector3,
  Matrix4,
  BackSide,
  FrontSide,
  NormalBlending,
  SRGBColorSpace,
  NoToneMapping,
  GLTFLoader,
  DRACOLoader
} from "./three-bundle.min.js";

const MOOD_INDEX = {
  quieto: 0,
  neutral: 0,
  escuchando: 1,
  listen: 1,
  pensando: 2,
  think: 2,
  feliz: 3,
  happy: 3,
  enojado: 4,
  alerta: 4,
  angry: 4
};

const ESTADOS = ["Neutral", "Listen", "Think", "Happy", "Angry"];

// En celular, redes lentas, ahorro de datos, movimiento reducido o sin WebGL devuelve false.
export function canRunRibbit3D(opts = {}) {
  if (typeof window === "undefined") return false;
  if (!opts.allowReducedMotion && window.matchMedia("(prefers-reduced-motion: reduce)").matches) {
    return false;
  }
  if (!opts.allowMobile) {
    if (window.matchMedia("(max-width: 960px)").matches) return false;
    if (window.matchMedia("(pointer: coarse)").matches && !window.matchMedia("(pointer: fine)").matches) {
      return false;
    }
  }
  const conn = navigator.connection || navigator.mozConnection || navigator.webkitConnection;
  if (conn && !opts.ignoreNetwork) {
    if (conn.saveData) return false;
    const eff = String(conn.effectiveType || "").toLowerCase();
    if (eff === "slow-2g" || eff === "2g" || eff === "3g") return false;
  }
  if (!opts.ignoreHardware && navigator.hardwareConcurrency && navigator.hardwareConcurrency <= 2) {
    return false;
  }
  try {
    const c = document.createElement("canvas");
    const gl = c.getContext("webgl2", { failIfMajorPerformanceCaveat: true }) ||
               c.getContext("webgl", { failIfMajorPerformanceCaveat: true });
    if (!gl) return false;
    const ext = gl.getExtension("WEBGL_lose_context");
    if (ext) ext.loseContext();
    return true;
  } catch (_) {
    return false;
  }
}

// ---------- shaders del orbe, halo y cara (misma matemática de ribbit_build.py) ----------

const COMMON_VERT = /* glsl */ `
  uniform vec3 uCamObj;
  varying vec3 vObjPos;
  varying vec3 vWorldNormal;
  varying vec3 vViewPos;
  varying vec2 vDisk;
  varying float vRadius;
  varying vec2 vUv0;

  void main() {
    vUv0 = uv;
    vObjPos = position;
    vec3 I = normalize(uCamObj - position);
    float b = length(cross(position, I));
    vec3 perpObj = position - I * dot(position, I);
    vec3 perpView = mat3(modelViewMatrix) * perpObj;
    float k = b / max(length(perpView.xy), 1e-4);
    vDisk = perpView.xy * k;
    vRadius = b;

    vec4 mvPos = modelViewMatrix * vec4(position, 1.0);
    vViewPos = mvPos.xyz;
    vWorldNormal = normalize(mat3(modelMatrix) * normal);
    gl_Position = projectionMatrix * mvPos;
  }
`;

const ORB_FRAG = /* glsl */ `
  precision highp float;

  uniform float uTime;
  uniform float uWeights[5];
  uniform float uHandVis;
  uniform float uIsHand;
  uniform vec2 uLightShift;
  uniform float uSlosh;

  varying vec3 vObjPos;
  varying vec3 vWorldNormal;
  varying vec3 vViewPos;
  varying vec2 vDisk;
  varying float vRadius;

  float sat(float x) { return clamp(x, 0.0, 1.0); }

  float paso(float a, float b, float x) {
    float t = sat((x - a) / (b - a));
    return t * t * (3.0 - 2.0 * t);
  }

  float gauss(float x, float s) {
    return exp(-(x * x) / (s * s));
  }

  float mancha(float x, float y, float cx, float cy, float sx, float sy, float ang) {
    float cs = cos(ang), sn = sin(ang);
    float dx = x - cx, dy = y - cy;
    float u = (dx * cs + dy * sn) / sx;
    float v = (dy * cs - dx * sn) / sy;
    return exp(-(u * u + v * v));
  }

  float elipse(float x, float y, float cx, float cy, float sx, float sy, float ang) {
    float cs = cos(ang), sn = sin(ang);
    float dx = x - cx, dy = y - cy;
    float u = (dx * cs + dy * sn) / sx;
    float v = (dy * cs - dx * sn) / sy;
    return sqrt(max(u * u + v * v, 0.0));
  }

  void main() {
    if (!gl_FrontFacing) discard;

    float x = vDisk.x;
    float y = vDisk.y;
    float r = vRadius;
    float ox = vObjPos.x;
    float oy = vObjPos.y;
    float t = uTime;

    float w0 = uWeights[0];
    float w1 = uWeights[1];
    float w2 = uWeights[2];
    float w3 = uWeights[3];
    float w4 = uWeights[4];
    float enojo = w4;

    // Base cromática: núcleo violeta arriba, zafiro al centro, cian abajo
    vec3 base = mix(vec3(0.27, 0.33, 0.64), vec3(0.50, 0.31, 0.88), mancha(x, y, -0.18, 0.42, 0.72, 0.62, 0.0));
    base = mix(base, vec3(0.42, 0.28, 0.74), mancha(x, y, -0.85, 0.10, 0.38, 0.60, 0.0) * 0.80);
    base = mix(base, vec3(0.21, 0.42, 0.64), paso(-0.10, 0.95, x * 0.60 - y * 0.75) * 0.85);

    vec3 rojo = mix(vec3(0.57, 0.19, 0.26), vec3(0.74, 0.42, 0.35), mancha(x, y, -0.32, 0.42, 0.45, 0.42, 0.0));
    rojo = mix(rojo, vec3(0.38, 0.13, 0.25), mancha(x, y, 0.72, 0.38, 0.45, 0.50, 0.0));
    rojo = mix(rojo, vec3(0.70, 0.30, 0.28), paso(0.0, 1.0, x * 0.50 - y * 0.80) * 0.70);

    if (uIsHand < 0.5) {
      // Feliz: núcleo cian que late y brillo rosado superior
      if (w3 > 0.001) {
        base = mix(base, vec3(0.62, 0.50, 0.86), mancha(x, y, -0.32, 0.35, 0.42, 0.34, 0.0) * w3 * 0.80);
        base = mix(base, vec3(0.40, 0.90, 0.90), mancha(x, y, 0.02, -0.06, 0.42, 0.50, 0.0) * w3 * (0.88 + 0.12 * sin(t * 3.1)));
      }

      float ry = oy - 0.03;
      float ro = sqrt(max(ox * ox + ry * ry, 1e-6));

      // Escuchando: ondas concéntricas acústicas
      if (w1 > 0.001) {
        float fase = fract(ro * 5.9 - t * 0.75);
        float anillo = gauss(fase - 0.5, 0.13) * paso(0.92, 0.55, ro) * paso(0.12, 0.30, ro);
        base = mix(base, vec3(0.72, 0.72, 1.0), anillo * w1 * 0.45);
      }

      // Pensando: remolino espiral de cuatro brazos (dos cian y dos violeta)
      if (w2 > 0.001) {
        float ang = atan(oy, ox);
        float giro = (ang - 3.0 * log(ro + 0.12) + t * 0.85) * 2.0;
        float sombra = paso(0.95, 0.72, ro);
        float b1 = pow(sat(sin(giro + 1.85) * 0.5 + 0.5), 5.0) * paso(0.08, 0.50, ro);
        float b2 = pow(sat(sin(giro + 4.99) * 0.5 + 0.5), 9.0) * paso(0.03, 0.25, ro);
        float fino = sin(giro * 3.0 + ro * 22.0) * 0.5 + 0.5;
        base = mix(base, vec3(0.42, 0.90, 0.96), b1 * (0.45 + 0.55 * fino) * sombra * w2 * 0.92);
        base = mix(base, vec3(0.68, 0.45, 0.96), b2 * (0.70 + 0.30 * fino) * sombra * w2 * 0.85);
      }

      // Ola líquida interior con inercia de cursor/scroll (uSlosh)
      float ola = -0.27 + uSlosh * 0.09 + (0.17 + 0.025 * sin(t * 1.3)) * cos((ox + 0.56 + 0.05 * sin(t * 1.05) + uSlosh * 0.22) * 3.78);
      float bajo = ola - oy;
      float dentro = paso(-0.004, 0.012, bajo);
      float fuerza = 1.0 - w2 * 0.75;
      float magenta = mancha(ox, oy, -0.66, -0.33, 0.30, 0.22, 0.0) * dentro * fuerza;
      base = mix(base, vec3(0.56, 0.27, 0.84), magenta * 0.85);
      rojo = mix(rojo, vec3(0.55, 0.19, 0.50), magenta * 0.90);

      float cinta = gauss(bajo - 0.13 + 0.11 * paso(0.30, 0.80, ox), 0.085)
                  * paso(-0.02, 0.07, bajo) * paso(-0.10, 0.42, ox) * paso(0.92, 0.50, ox) * fuerza;
      vec3 tono = mix(vec3(0.34, 0.84, 0.92), vec3(0.93, 0.68, 0.90), w3);
      base = mix(base, tono, cinta * 0.92);
      rojo = mix(rojo, vec3(0.93, 0.54, 0.34), cinta * 0.92);

      float velo = exp(-max(bajo, 0.0) * 7.0) * dentro * fuerza;
      base += vec3(0.03, 0.06, 0.08) * velo;
      float filo = gauss(bajo - 0.004, 0.012) * paso(-0.95, -0.40, ox) * fuerza;
      base += vec3(0.15, 0.17, 0.19) * filo;
      rojo += vec3(0.17, 0.08, 0.11) * filo;
    }

    // Doble casco de vidrio translúcido + antialiasing analítico por derivada de pantalla (fwidth)
    float aa = max(fwidth(r) * 1.45, 0.016);
    float lado = paso(-0.75, 0.75, x * 0.62 - y * 0.78);
    vec3 borde = mix(mix(vec3(0.76, 0.62, 0.98), vec3(0.58, 0.84, 0.98), lado), vec3(0.96, 0.55, 0.50), enojo);
    float ancho = uIsHand > 0.5 ? 2.6 : 1.0;
    vec3 casco = mix(mix(vec3(0.36, 0.28, 0.67), vec3(0.21, 0.39, 0.60), lado), vec3(0.47, 0.18, 0.22), enojo);

    vec3 c = mix(base, rojo, enojo);
    float enCasco = paso(0.872 - aa * 0.4, 0.888 + aa * 0.4, r);
    c = mix(c, casco, enCasco * 0.82);
    c += borde * (paso(0.91, 1.0, r) * 0.15);

    float izq = 0.35 + 0.65 * max(paso(0.20, -0.90, x), paso(-0.10, -0.90, y));
    c += vec3(0.90, 0.92, 1.0) * (gauss(r - 0.868, max(0.014, aa * 0.85)) * izq * 0.19);
    c += vec3(0.90, 0.92, 1.0) * (paso(0.70, 0.88, r) * (1.0 - enCasco) * izq * 0.13);
    c = mix(c, borde, gauss(r - (1.0 - 0.018 * ancho), max(0.016 * ancho, aa * 0.95)) * 0.85);

    // Ventanas de reflexión de cristal (se desplazan sutilmente con el cursor para dar paralaje físico)
    float lx = uLightShift.x * 0.055;
    float ly = uLightShift.y * 0.055;
    float interior = 1.0 - enCasco;
    float e1 = elipse(x - lx, y - ly, -0.11, 0.40, 0.665, 0.475, 0.0);
    float v1 = paso(1.0, 0.975, e1) * paso(-0.12, 0.75, y - ly) * (0.55 + 0.45 * paso(0.45, 1.0, e1));
    c += vec3(0.85, 0.82, 0.80) * (v1 * interior * 0.16);

    float e2 = elipse(x + lx * 0.7, y + ly * 0.7, 0.12, -0.40, 0.66, 0.475, 0.0);
    float v2 = paso(1.0, 0.97, e2) * paso(-0.40, -0.88, y + ly * 0.7) * (0.50 + 0.50 * paso(0.50, 1.0, e2));
    c += vec3(0.80, 0.90, 0.90) * (v2 * interior * 0.14);

    float ang48 = 0.837758;
    float ang45 = 0.785398;
    float brillo = paso(1.12, 0.72, elipse(x - lx * 1.3, y - ly * 1.3, -0.525, 0.555, 0.148, 0.078, ang48));
    c = mix(c, vec3(0.88, 0.82, 0.97), brillo * 0.78);
    c += vec3(0.80, 0.90, 1.0) * (paso(1.20, 0.30, elipse(x + lx, y + ly, 0.565, -0.555, 0.10, 0.055, ang48)) * 0.20);

    c = mix(c, vec3(0.97, 0.97, 1.0), mancha(x - lx * 0.5, y - ly * 0.5, -0.655, 0.675, 0.125, 0.022, ang45) * 0.85);
    c = mix(c, vec3(0.97, 0.97, 1.0), mancha(x + lx * 0.5, y + ly * 0.5, 0.655, -0.675, 0.125, 0.022, ang45) * 0.70);
    c = mix(c, vec3(0.97, 0.97, 1.0), mancha(x + lx * 0.5, y + ly * 0.5, 0.600, -0.735, 0.060, 0.022, ang45) * 0.35);

    // Especular clearcoat adicional 3D por dirección de luz del cursor
    vec3 N = normalize(vWorldNormal);
    vec3 V = normalize(-vViewPos);
    vec3 L = normalize(vec3(-0.45 + uLightShift.x * 0.65, 0.55 + uLightShift.y * 0.65, 0.85));
    vec3 H = normalize(L + V);
    float spec = pow(max(dot(N, H), 0.0), 72.0) * 0.14;
    c += vec3(0.92, 0.95, 1.0) * spec;

    if (uIsHand > 0.5) {
      c = c * 1.14 + vec3(0.08);
    }

    // Realce de luminancia para igualar el brillo EEVEE sobre fondos oscuros
    c *= 1.22;

    // Conversión luminancia -> alfa con borde supersuave antialiaseado por fwidth(r)
    float m = sat(max(max(c.r, c.g), max(c.b, 0.001)));
    vec3 outRgb = sat(c.r / m) * vec3(1.0, 0.0, 0.0)
                + sat(c.g / m) * vec3(0.0, 1.0, 0.0)
                + sat(c.b / m) * vec3(0.0, 0.0, 1.0);
    float limite = smoothstep(1.0, 1.0 - aa * 1.35, r) * sat(uHandVis);
    gl_FragColor = vec4(outRgb, m * limite);
  }
`;

const HALO_FRAG = /* glsl */ `
  precision highp float;

  uniform float uWeights[5];
  uniform float uGlow;

  varying vec2 vDisk;
  varying float vRadius;

  float sat(float x) { return clamp(x, 0.0, 1.0); }
  float paso(float a, float b, float x) {
    float t = sat((x - a) / (b - a));
    return t * t * (3.0 - 2.0 * t);
  }

  void main() {
    if (gl_FrontFacing) discard;
    float x = vDisk.x;
    float y = vDisk.y;
    float r = vRadius;

    float enojo = uWeights[4];
    float fuerza = uGlow * (uWeights[0] + 1.05 * uWeights[1] + 0.95 * uWeights[2] + 1.15 * uWeights[3] + 0.85 * uWeights[4]);
    float lado = paso(-0.90, 0.90, x * 0.62 - y * 0.78);
    vec3 c = mix(mix(vec3(0.54, 0.38, 1.0), vec3(0.29, 0.74, 1.0), lado), vec3(1.0, 0.37, 0.31), enojo);
    float a = 0.37 * exp((r - 1.0) * (-1.0 / 0.172)) * paso(1.68, 1.25, r) * paso(0.985, 1.0, r);
    vec3 ca = c * (a * fuerza);
    float m = sat(max(max(ca.r, ca.g), max(ca.b, 0.001)));
    gl_FragColor = vec4(clamp(ca / m, 0.0, 1.0), m);
  }
`;

const FACE_VERT = /* glsl */ `
  #include <common>
  #include <morphtarget_pars_vertex>
  varying vec2 vUv0;

  void main() {
    vUv0 = uv;
    #include <begin_vertex>
    #include <morphtarget_vertex>
    gl_Position = projectionMatrix * modelViewMatrix * vec4(transformed, 1.0);
  }
`;

const FACE_FRAG = /* glsl */ `
  precision highp float;
  void main() {
    gl_FragColor = vec4(1.0, 1.0, 1.0, 1.0);
  }
`;

const FACE_GLOW_FRAG = /* glsl */ `
  precision highp float;
  uniform float uAngry;
  varying vec2 vUv0;

  void main() {
    float b = clamp(vUv0.x, 0.0, 1.0);
    float caida = 1.0 - b;
    vec3 col = mix(vec3(0.74, 0.80, 1.0), vec3(1.0, 0.36, 0.36), uAngry);
    vec3 c = col * (clamp(caida * 1.75, 0.0, 1.0) * caida * 1.15);
    float m = clamp(max(max(c.r, c.g), max(c.b, 0.001)), 0.0, 1.0);
    gl_FragColor = vec4(clamp(c / m, 0.0, 1.0), m * 0.88);
  }
`;

// Caché compartida del GLB para no decodificar Draco más de una vez.
let _cachedGltfPromise = null;

function loadRibbitGltf(glbUrl, dracoPath) {
  if (_cachedGltfPromise) return _cachedGltfPromise;
  _cachedGltfPromise = new Promise((resolve, reject) => {
    const draco = new DRACOLoader();
    draco.setDecoderPath(dracoPath);
    const loader = new GLTFLoader();
    loader.setDRACOLoader(draco);
    loader.load(
      glbUrl,
      (gltf) => {
        draco.dispose();
        resolve(gltf);
      },
      undefined,
      (err) => {
        draco.dispose();
        _cachedGltfPromise = null;
        reject(err);
      }
    );
  });
  return _cachedGltfPromise;
}

export async function createRibbit3D(container, options = {}) {
  const glbUrl = options.glbUrl || "assets/ribbit.glb";
  const dracoPath = options.dracoPath || "ribbit3d/draco/";
  const materialMode = options.materialMode || "shader"; // "shader" (fiel a ribbit.blend) o "physical" (MeshPhysicalMaterial)

  const gltf = await loadRibbitGltf(glbUrl, dracoPath);

  const canvas = document.createElement("canvas");
  canvas.className = "ribbit-3d-canvas";
  canvas.setAttribute("aria-hidden", "true");

  const renderer = new WebGLRenderer({
    canvas,
    alpha: true,
    antialias: true,
    powerPreference: "low-power",
    premultipliedAlpha: true
  });
  renderer.outputColorSpace = SRGBColorSpace;
  renderer.toneMapping = NoToneMapping;
  renderer.setClearColor(0x000000, 0);

  const scene = new Scene();
  // Misma geometría óptica de Ribbit_Camara en Blender (distancia 30, encuadre radio ~1.66 para calzar 83.6 % del cuadro)
  const camera = new PerspectiveCamera(6.34, 1, 10, 60);
  camera.position.set(0, 0, 30);
  camera.lookAt(0, 0, 0);

  const root = gltf.scene.clone(true);
  scene.add(root);

  const nodes = {};
  root.traverse((obj) => {
    if (obj.name) nodes[obj.name] = obj;
  });

  const ctrl = nodes.Ribbit_CTRL || root;
  const vida = nodes.Ribbit_Vida || ctrl;
  const squashNode = nodes.Ribbit_Squash || vida;
  const mirada = nodes.Ribbit_Mirada;
  const orb = nodes.Ribbit_Orb;
  const halo = nodes.Ribbit_Halo;
  const face = nodes.Ribbit_Face;
  const faceGlow = nodes.Ribbit_Face_Glow;
  const mouth = nodes.Ribbit_Mouth;
  const handLEntry = nodes.Ribbit_Mano_L_Entrada;
  const handREntry = nodes.Ribbit_Mano_R_Entrada;
  const handL = nodes.Ribbit_Mano_L;
  const handR = nodes.Ribbit_Mano_R;
  const handLOrb = nodes.Ribbit_Mano_L_Orb;
  const handROrb = nodes.Ribbit_Mano_R_Orb;

  const restHandLEntry = handLEntry ? handLEntry.position.clone() : new Vector3(-1.42, -0.12, 0.25);
  const restHandREntry = handREntry ? handREntry.position.clone() : new Vector3(1.42, -0.10, 0.25);

  const sharedWeights = [1, 0, 0, 0, 0];
  const lightShift = new Vector2(0, 0);

  const makeOrbMaterial = (isHand) => {
    if (materialMode === "physical") {
      return new MeshPhysicalMaterial({
        color: new Color(0x6366f1),
        emissive: new Color(0x312e81),
        emissiveIntensity: 0.55,
        roughness: 0.1,
        metalness: 0.0,
        ior: 1.22,
        transmission: 0.72,
        thickness: 1.2,
        clearcoat: 1.0,
        clearcoatRoughness: 0.06,
        iridescence: 0.5,
        iridescenceIOR: 1.3,
        transparent: true,
        opacity: 0.92,
        depthWrite: false
      });
    }
    return new ShaderMaterial({
      vertexShader: COMMON_VERT,
      fragmentShader: ORB_FRAG,
      transparent: true,
      depthWrite: false,
      depthTest: true,
      blending: NormalBlending,
      toneMapped: false,
      uniforms: {
        uCamObj: { value: new Vector3(0, 0, 30) },
        uTime: { value: 0 },
        uWeights: { value: sharedWeights },
        uHandVis: { value: isHand ? 0 : 1 },
        uIsHand: { value: isHand ? 1 : 0 },
        uLightShift: { value: lightShift },
        uSlosh: { value: 0 }
      }
    });
  };

  const orbMat = makeOrbMaterial(false);
  const handLMat = makeOrbMaterial(true);
  const handRMat = makeOrbMaterial(true);

  const haloMat = new ShaderMaterial({
    vertexShader: COMMON_VERT,
    fragmentShader: HALO_FRAG,
    side: BackSide,
    transparent: true,
    depthWrite: false,
    depthTest: false,
    blending: NormalBlending,
    toneMapped: false,
    uniforms: {
      uCamObj: { value: new Vector3(0, 0, 30) },
      uWeights: { value: sharedWeights },
      uGlow: { value: 1.0 }
    }
  });

  const faceMat = new ShaderMaterial({
    vertexShader: FACE_VERT,
    fragmentShader: FACE_FRAG,
    transparent: true,
    depthWrite: false,
    depthTest: false,
    blending: NormalBlending,
    toneMapped: false
  });

  const faceGlowMat = new ShaderMaterial({
    vertexShader: FACE_VERT,
    fragmentShader: FACE_GLOW_FRAG,
    transparent: true,
    depthWrite: false,
    depthTest: false,
    blending: NormalBlending,
    toneMapped: false,
    uniforms: {
      uAngry: { value: 0 }
    }
  });

  if (materialMode === "physical") {
    scene.add(new AmbientLight(0xc7d2fe, 1.2));
    const dir = new DirectionalLight(0xffffff, 2.2);
    dir.position.set(-4, 6, 10);
    scene.add(dir);
  }

  if (halo) {
    halo.material = haloMat;
    halo.renderOrder = 1;
    halo.frustumCulled = false;
  }
  if (orb) {
    orb.material = orbMat;
    orb.renderOrder = 2;
    orb.frustumCulled = false;
  }
  if (faceGlow) {
    faceGlow.material = faceGlowMat;
    faceGlow.renderOrder = 3;
    faceGlow.frustumCulled = false;
  }
  if (face) {
    face.material = faceMat;
    face.renderOrder = 4;
    face.frustumCulled = false;
  }
  if (mouth) {
    mouth.material = faceMat;
    mouth.renderOrder = 4;
    mouth.frustumCulled = false;
    mouth.visible = false;
  }
  if (handLOrb) {
    handLOrb.material = handLMat;
    handLOrb.renderOrder = 5;
    handLOrb.visible = false;
  }
  if (handROrb) {
    handROrb.material = handRMat;
    handROrb.renderOrder = 5;
    handROrb.visible = false;
  }

  // Estado interno animado a 60 fps
  let stateCurr = MOOD_INDEX[options.initialState] ?? 0;
  let statePrev = stateCurr;
  let mix = 1.0;

  let targetLookX = 0;
  let targetLookY = 0;
  let curLookX = 0;
  let curLookY = 0;

  let scrollImpulse = 0;
  let slosh = 0;
  let sloshVel = 0;

  let hopTime = -1;
  let shakeTime = -1;
  let winkTime = -1;
  let waveTime = -1;
  let mouthOpen = 0;
  let mouthTalk = 0;

  let nextAutoBlink = 1.8 + Math.random() * 1.8;
  let blinkElapsed = -1;
  let manualBlink = 0;

  let running = true;
  let visible = true;
  let destroyed = false;
  let rafId = 0;
  let lastNow = performance.now();
  let totalTime = 0;
  let hostEl = container;

  const invMat = new Matrix4();
  const camWorld = new Vector3();

  const updateCamUniform = (mesh, mat) => {
    if (!mesh || !mat || !mat.uniforms || !mat.uniforms.uCamObj) return;
    mesh.updateWorldMatrix(true, false);
    invMat.copy(mesh.matrixWorld).invert();
    camWorld.copy(camera.position).applyMatrix4(invMat);
    mat.uniforms.uCamObj.value.copy(camWorld);
  };

  const syncSize = () => {
    if (!hostEl || destroyed) return;
    // Usa clientWidth/offsetWidth (sin afectarse por CSS transform: scale de entrada) y supersampling >= 3x
    const cssW = Math.max(64, hostEl.clientWidth || hostEl.offsetWidth || 88);
    const cssH = Math.max(64, hostEl.clientHeight || hostEl.offsetHeight || 88);
    const ssaa = Math.min(4, Math.max(window.devicePixelRatio || 1, 3));
    renderer.setPixelRatio(ssaa);
    renderer.setSize(cssW, cssH, false);
    camera.aspect = cssW / cssH;
    camera.updateProjectionMatrix();
  };

  const applyMorph = (mesh, name, val) => {
    if (!mesh || !mesh.morphTargetDictionary || !mesh.morphTargetInfluences) return;
    const idx = mesh.morphTargetDictionary[name];
    if (idx !== undefined) mesh.morphTargetInfluences[idx] = val;
  };

  const step = (now) => {
    if (destroyed) return;
    const dt = Math.min(0.06, Math.max(0.001, (now - lastNow) / 1000));
    lastNow = now;
    totalTime += dt;

    // Transición de ánimo suave con curva S (sin cortes al empezar ni al terminar)
    if (mix < 1.0) {
      mix = Math.min(1.0, mix + dt * 2.2);
    }
    const sMix = mix * mix * (3.0 - 2.0 * mix);

    for (let k = 0; k < 5; k++) {
      const m = sMix * (stateCurr === k ? 1 : 0) + (1.0 - sMix) * (statePrev === k ? 1 : 0);
      sharedWeights[k] = m;
    }

    // Parpadeo natural periódico
    nextAutoBlink -= dt;
    if (nextAutoBlink <= 0 && blinkElapsed < 0) {
      blinkElapsed = 0;
      nextAutoBlink = 2.4 + Math.random() * 2.8;
    }
    let autoBlink = 0;
    if (blinkElapsed >= 0) {
      blinkElapsed += dt;
      if (blinkElapsed < 0.07) autoBlink = blinkElapsed / 0.07;
      else if (blinkElapsed < 0.11) autoBlink = 1.0;
      else if (blinkElapsed < 0.24) autoBlink = 1.0 - (blinkElapsed - 0.11) / 0.13;
      else {
        blinkElapsed = -1;
        autoBlink = 0;
      }
    }

    const transBlink = stateCurr !== statePrev ? Math.min(1.0, 4.8 * sMix * (1.0 - sMix)) : 0;
    const lid = Math.max(manualBlink, autoBlink, transBlink);

    // Guiño puntual
    let winkR = 0;
    let winkTilt = 0;
    if (winkTime >= 0) {
      winkTime += dt;
      if (winkTime < 0.09) winkR = winkTime / 0.09;
      else if (winkTime < 0.28) winkR = 1.0;
      else if (winkTime < 0.44) winkR = 1.0 - (winkTime - 0.28) / 0.16;
      else winkTime = -1;
      if (winkTime >= 0) winkTilt = Math.sin(Math.min(1, winkTime / 0.44) * Math.PI) * 0.38;
    }

    // Seguimiento del cursor amortiguado + micro-movimiento orgánico de vida
    const microX = 0.08 * Math.sin(totalTime * 1.15);
    const microY = 0.05 * Math.cos(totalTime * 0.92);
    const damp = 1.0 - Math.exp(-dt * 9.5);
    curLookX += (targetLookX + microX - curLookX) * damp;
    curLookY += (targetLookY + microY - curLookY) * damp;
    lightShift.set(curLookX, curLookY);

    // Inercia líquida interior (resorte amortiguado)
    scrollImpulse *= Math.exp(-dt * 7.5);
    const sloshTarget = curLookX * 0.32 + scrollImpulse * 0.55;
    sloshVel += (sloshTarget - slosh) * dt * 28.0;
    sloshVel *= Math.exp(-dt * 5.2);
    slosh += sloshVel * dt;

    // Respiración y flotación base (Ribbit_Vida)
    const breath = 1.0 + 0.024 * (0.5 - 0.5 * Math.cos(totalTime * Math.PI));
    const floatY = 0.036 * Math.sin(totalTime * 2.15);
    const thinkSway = sharedWeights[2] * 0.18 * Math.sin(totalTime * 1.8);
    vida.scale.setScalar(breath);
    vida.position.set(0, floatY, 0);
    vida.rotation.z = thinkSway;

    // Salto (feliz / clic) y sacudida (enojado)
    let jump = 0;
    let squash = 0.028 * Math.sin(totalTime * Math.PI + 0.7) + Math.max(-0.26, Math.min(0.26, scrollImpulse * 0.22));
    let side = 0;
    let glowBoost = 1.18 + 0.10 * (0.5 - 0.5 * Math.cos(totalTime * Math.PI));

    if (hopTime >= 0) {
      hopTime += dt;
      const p = hopTime / 0.76;
      if (p < 1.0) {
        // Curva continua C1 de principio a fin (cero saltos de escala o brillo)
        const env = Math.sin(p * Math.PI);
        if (p < 0.20) {
          squash -= 0.26 * Math.sin((p / 0.20) * Math.PI);
        } else if (p < 0.68) {
          const u = (p - 0.20) / 0.48;
          const arc = Math.sin(u * Math.PI);
          jump = 0.18 * arc;
          squash += 0.20 * arc;
        } else {
          const u = (p - 0.68) / 0.32;
          squash -= 0.10 * Math.sin(u * Math.PI) * (1.0 - u);
        }
        glowBoost += 0.18 * env * env;
      } else {
        hopTime = -1;
      }
    }

    if (shakeTime >= 0) {
      shakeTime += dt;
      if (shakeTime < 0.75) {
        const decay = 1.0 - shakeTime / 0.75;
        side = Math.sin(shakeTime * 46.0) * 0.26 * decay;
        squash -= 0.14 * decay;
        glowBoost = 1.45;
      } else {
        shakeTime = -1;
      }
    }

    // Saludo con mano derecha translúcida SIN cambiar el FOV de cámara (mantiene exactamente el mismo tamaño siempre)
    let waveTilt = 0;
    if (handROrb && handREntry && handR) {
      if (waveTime >= 0) {
        waveTime += dt;
        const dur = 2.1;
        if (waveTime < dur) {
          handROrb.visible = true;
          const eIn = Math.min(1, waveTime / 0.42);
          const eOut = Math.min(1, Math.max(0, (dur - waveTime) / 0.48));
          const sIn = 0.5 - 0.5 * Math.cos(eIn * Math.PI);
          const sOut = 0.5 - 0.5 * Math.cos(eOut * Math.PI);
          const vis = sIn * sOut;
          const tuck = 1.0 - vis;
          // La mano sale desde dentro del orbe hacia arriba a la derecha, dentro del encuadre fijo de 6.34°
          handREntry.position.set(
            1.14 - 0.58 * tuck,
            0.28 - 0.42 * tuck,
            0.34
          );
          const osc = Math.sin(waveTime * 13.5) * vis;
          handR.position.x = 0.12 * osc;
          handR.rotation.z = -0.40 * osc;
          const s = Math.max(0.005, vis);
          handROrb.scale.set(0.205 * s, 0.26 * s, 0.185 * s);
          if (handRMat.uniforms && handRMat.uniforms.uHandVis) {
            handRMat.uniforms.uHandVis.value = vis;
          }
          waveTilt = 0.22 * vis;
        } else {
          waveTime = -1;
          handROrb.visible = false;
          if (handRMat.uniforms && handRMat.uniforms.uHandVis) {
            handRMat.uniforms.uHandVis.value = 0;
          }
        }
      }
    }

    // Deformación squash & stretch y orientación hacia el cursor (escala base estable para evitar cambios de tamaño entre ánimos)
    const tam = 1.0 - 0.08 * sharedWeights[4];
    squashNode.scale.set(
      tam * (1 - 0.22 * squash),
      tam * (1 + 0.38 * squash),
      tam * (1 - 0.22 * squash)
    );
    squashNode.position.set(0.38 * side, jump + 0.2 * Math.min(squash, 0), 0);
    squashNode.rotation.z = -0.26 * (curLookX * 0.55 + winkTilt + waveTilt);
    squashNode.rotation.y = 0.30 * curLookX;
    squashNode.rotation.x = -0.18 * curLookY;

    if (mirada) {
      mirada.rotation.y = Math.max(-0.52, Math.min(0.52, 0.44 * curLookX));
      mirada.rotation.x = Math.max(-0.44, Math.min(0.44, -0.36 * curLookY));
    }

    // Morph targets de ojos y resplandor
    for (const m of [face, faceGlow]) {
      if (!m) continue;
      for (let k = 1; k < 5; k++) {
        applyMorph(m, "Eyes_" + ESTADOS[k], sharedWeights[k]);
      }
      for (let k = 0; k < 5; k++) {
        applyMorph(m, "Blink_L_" + ESTADOS[k], sharedWeights[k] * lid);
        applyMorph(m, "Blink_R_" + ESTADOS[k], sharedWeights[k] * Math.max(lid, winkR));
      }
    }

    if (mouth) {
      mouth.visible = mouthOpen > 0.01;
      if (mouth.visible) {
        applyMorph(mouth, "Mouth_Open", mouthOpen * (1 - mouthTalk));
        applyMorph(mouth, "Mouth_Talk", mouthOpen * mouthTalk);
      }
    }

    // Uniforms de shaders
    if (orbMat.uniforms) {
      orbMat.uniforms.uTime.value = totalTime;
      orbMat.uniforms.uSlosh.value = slosh;
      updateCamUniform(orb, orbMat);
    }
    if (handROrb && handROrb.visible && handRMat.uniforms) {
      handRMat.uniforms.uTime.value = totalTime;
      updateCamUniform(handROrb, handRMat);
    }
    if (haloMat.uniforms) {
      haloMat.uniforms.uGlow.value = glowBoost;
      updateCamUniform(halo, haloMat);
    }
    if (faceGlowMat.uniforms) {
      faceGlowMat.uniforms.uAngry.value = sharedWeights[4];
    }

    renderer.render(scene, camera);

    if (running && visible && !document.hidden) {
      rafId = window.requestAnimationFrame(step);
    } else {
      rafId = 0;
    }
  };

  const ensureLoop = () => {
    if (!rafId && running && visible && !document.hidden && !destroyed) {
      lastNow = performance.now();
      rafId = window.requestAnimationFrame(step);
    }
  };

  const onVisibility = () => {
    if (!document.hidden) ensureLoop();
  };
  document.addEventListener("visibilitychange", onVisibility);

  let resizeObs = null;
  const attachTo = (nextHost) => {
    if (destroyed || !nextHost) return;
    hostEl = nextHost;
    if (canvas.parentNode !== hostEl) {
      hostEl.appendChild(canvas);
    }
    if (resizeObs) resizeObs.disconnect();
    if ("ResizeObserver" in window) {
      resizeObs = new ResizeObserver(() => syncSize());
      resizeObs.observe(hostEl);
    }
    syncSize();
    ensureLoop();
  };

  const onContextLost = (ev) => {
    ev.preventDefault();
    running = false;
    if (rafId) {
      window.cancelAnimationFrame(rafId);
      rafId = 0;
    }
    if (typeof options.onFallback === "function") options.onFallback("webglcontextlost");
  };
  canvas.addEventListener("webglcontextlost", onContextLost);

  attachTo(container);
  // Renderiza el primer cuadro de inmediato antes de mostrar el canvas para evitar parpadeo en blanco.
  step(performance.now());

  return {
    canvas,
    /** Cambia el ánimo ("quieto" | "escuchando" | "pensando" | "feliz" | "enojado") con transición y parpadeo. */
    setState(name, opts = {}) {
      const next = MOOD_INDEX[String(name || "").toLowerCase()] ?? 0;
      if (next !== stateCurr) {
        statePrev = mix > 0.5 ? stateCurr : statePrev;
        stateCurr = next;
        mix = 0.0;
      }
      if (opts.hop || (next === 3 && opts.react !== false)) hopTime = 0;
      if (opts.shake || next === 4) shakeTime = 0;
      ensureLoop();
    },
    getState() {
      return ["quieto", "escuchando", "pensando", "feliz", "enojado"][stateCurr] || "quieto";
    },
    /** Apunta la mirada en coordenadas normalizadas [-1..1] (x derecha, y arriba). */
    setPointer(nx, ny) {
      targetLookX = Math.max(-1, Math.min(1, Number(nx) || 0));
      targetLookY = Math.max(-1, Math.min(1, Number(ny) || 0));
      ensureLoop();
    },
    /** Aplica impulso vertical de scroll (velocidad firmada). */
    addScrollImpulse(delta) {
      scrollImpulse = Math.max(-1.6, Math.min(1.6, scrollImpulse + delta));
      ensureLoop();
    },
    /** Controla apertura y forma de la boca [0..1] (útil para TTS en el asistente de la ISO). */
    setMouth(open = 0, talk = 0) {
      mouthOpen = Math.max(0, Math.min(1, open));
      mouthTalk = Math.max(0, Math.min(1, talk));
      ensureLoop();
    },
    setBlink(val = 0) {
      manualBlink = Math.max(0, Math.min(1, val));
      ensureLoop();
    },
    blink() {
      blinkElapsed = 0;
      ensureLoop();
    },
    wink() {
      winkTime = 0;
      ensureLoop();
    },
    hop() {
      hopTime = 0;
      ensureLoop();
    },
    shake() {
      shakeTime = 0;
      ensureLoop();
    },
    wave() {
      waveTime = 0;
      ensureLoop();
    },
    /** Reubica el mismo contexto WebGL en otro contenedor (ej. Hero <-> Buddy al hacer scroll). */
    mount(nextHost) {
      attachTo(nextHost);
    },
    setVisible(v) {
      visible = Boolean(v);
      if (visible) ensureLoop();
    },
    destroy() {
      if (destroyed) return;
      destroyed = true;
      running = false;
      if (rafId) window.cancelAnimationFrame(rafId);
      document.removeEventListener("visibilitychange", onVisibility);
      canvas.removeEventListener("webglcontextlost", onContextLost);
      if (resizeObs) resizeObs.disconnect();
      if (canvas.parentNode) canvas.parentNode.removeChild(canvas);
      orbMat.dispose();
      handLMat.dispose();
      handRMat.dispose();
      haloMat.dispose();
      faceMat.dispose();
      faceGlowMat.dispose();
      renderer.dispose();
    }
  };
}
