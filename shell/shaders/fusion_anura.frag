#version 440
// AnuraOS · «Fusión Anura»: el fondo del usuario en el arranque, el bloqueo y el desbloqueo.
//   Arranque → bloqueo: desde el tono de arranque emerge el fondo con un zoom suave (uBoot).
//   Bloqueo («Brisa de Lago»): zoom 1,07×, desenfoque óptico, velo para el reloj, agua en el tercio
//     inferior (uWater) y micro-paralaje con el cursor (uMouse). uLook dosifica todo ese aspecto:
//     bajo hyprlock (fondo plano) vale 0, para que el paso de hyprlock a la onda no salte.
//   Desbloqueo («Gota de Cristal»): un anillo nace en uOrigin y llega a la esquina más lejana; dentro
//     el agua se calma y enfoca, y con uReveal el interior se vuelve transparente: aparece el
//     escritorio de verdad, no una foto de él. El destello del anillo toma el color del fondo (uTint).
// uLowPower (llvmpipe o máquina virtual): sin desenfoque de 9 muestras, sin agua y sin paralaje.
// Se compila con: /usr/lib/qt6/bin/qsb --qt6 -o fusion_anura.frag.qsb fusion_anura.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 uRes;
    float uTime;
    float uBoot;
    float uUnlock;
    float uPulse;
    float uDark;
    float uWater;    // 1.0 en fondos de lago (o con «Brisa en el agua»), 0.0 en otros
    float uLowPower; // 1.0 en llvmpipe
    float uLook;     // 0..1: cuánto aspecto de bloqueo (zoom, desenfoque, velo, agua, paralaje)
    float uDim;      // atenuación pareja (la de hyprlock de noche: 0.1)
    float uReveal;   // 1.0: el interior del anillo se vuelve transparente
    vec3 uTint;      // color dominante del fondo (Theme.wallTint)
    vec2 uOrigin;    // origen normalizado 0..1 (de arriba abajo en Qt 6)
    vec2 uMouse;     // cursor −1..1, solo en el bloqueo
    vec4 uDrop0;     // gotas en el agua al escribir la contraseña: x, y, avance 0..1, fuerza
    vec4 uDrop1;
    vec4 uDrop2;
    vec2 uFit;       // parte de la foto que se ve al llenar la pantalla sin deformarla
};

layout(binding = 1) uniform sampler2D source;

vec3 sampleSrc(vec2 uv) {
    return texture(source, (clamp(uv, vec2(0.002), vec2(0.998)) - 0.5) * uFit + 0.5).rgb;
}

vec3 sampleBlur(vec2 uv, float radius) {
    if (radius < 0.00025 || uLowPower > 0.5) {
        return sampleSrc(uv);
    }
    vec2 aspect = vec2(uRes.y / max(1.0, uRes.x), 1.0);
    vec2 r = radius * aspect;
    vec3 acc = sampleSrc(uv) * 0.24;
    acc += sampleSrc(uv + vec2( 1.0,  0.0) * r) * 0.095;
    acc += sampleSrc(uv + vec2(-1.0,  0.0) * r) * 0.095;
    acc += sampleSrc(uv + vec2( 0.0,  1.0) * r) * 0.095;
    acc += sampleSrc(uv + vec2( 0.0, -1.0) * r) * 0.095;
    acc += sampleSrc(uv + vec2( 0.707,  0.707) * r) * 0.095;
    acc += sampleSrc(uv + vec2(-0.707,  0.707) * r) * 0.095;
    acc += sampleSrc(uv + vec2( 0.707, -0.707) * r) * 0.095;
    acc += sampleSrc(uv + vec2(-0.707, -0.707) * r) * 0.095;
    return acc;
}

// anillo de una gota visto en perspectiva: ancho y bajo, se apaga al abrirse. Suma el brillo de la cresta en `luz`
vec2 drop(vec4 d, vec2 uv, vec2 aspect, inout float luz) {
    if (d.z <= 0.0 || d.z >= 1.0) return vec2(0.0);
    vec2 q = (uv - d.xy) * aspect * vec2(1.0, 3.4);
    float r = max(0.0001, length(q));
    float e = r - d.z * 0.62;
    float fade = 1.0 - d.z;
    float w = sin(e * 95.0) * exp(-e * e / 0.0036) * fade * fade * d.w;
    luz += max(0.0, w);
    return q / r * vec2(1.0, 0.3) * w * 0.009;
}

void main() {
    vec2 vUv = qt_TexCoord0;
    vec2 aspectVec = vec2(uRes.x / max(1.0, uRes.y), 1.0);
    vec2 centered = (vUv - uOrigin) * aspectVec;
    float dist = length(centered);
    vec2 radialDir = dist > 0.0001 ? centered / dist : vec2(0.0, 1.0);
    float centerDist = length((vUv - 0.5) * aspectVec);

    vec3 adaptiveTint = mix(uTint, vec3(0.95, 0.97, 1.0), 0.42);

    float dTL = length((vec2(0.0, 0.0) - uOrigin) * aspectVec);
    float dTR = length((vec2(1.0, 0.0) - uOrigin) * aspectVec);
    float dBL = length((vec2(0.0, 1.0) - uOrigin) * aspectVec);
    float dBR = length((vec2(1.0, 1.0) - uOrigin) * aspectVec);
    float maxDist = max(max(dTL, dTR), max(dBL, dBR)) + 0.14;

    float lockMask = (1.0 - uUnlock) * uLook;
    float baseZoom = 1.0 + 0.07 * lockMask + 0.05 * (1.0 - uBoot);
    vec2 uv = (vUv - 0.5) / baseZoom + 0.5;
    if (uLowPower < 0.5) {
        uv += uMouse * 0.008 * lockMask;
    }

    float ringR = uUnlock * maxDist;
    float ringDelta = dist - ringR;
    float ringEnv = exp(-pow(max(0.0001, abs(ringDelta) / 0.10), 1.9)) * uPulse;
    float wave = sin(ringDelta * 44.0) * 0.015 * ringEnv;

    float outsideMask = smoothstep(ringR - 0.12, ringR + 0.08, dist);
    // la foto queda nítida en el bloqueo: el desenfoque de 9 muestras dejaba bloques, como censurada
    float blurAmt = 0.003 * (1.0 - uBoot);

    float waterMask = (uLowPower > 0.5) ? 0.0 : uWater * smoothstep(0.51, 0.74, vUv.y) * outsideMask * lockMask;
    float w1 = sin(vUv.y * 105.0 - uTime * 2.1 + sin(vUv.x * 16.0 + uTime * 0.8) * 1.4);
    float w2 = cos(vUv.y * 68.0 + uTime * 1.5 - vUv.x * 12.0);
    vec2 waterOffset = vec2(w1 * 0.0028 + w2 * 0.0014, w2 * 0.0009) * waterMask;

    float luz = 0.0;
    vec2 gotas = drop(uDrop0, vUv, aspectVec, luz) + drop(uDrop1, vUv, aspectVec, luz) + drop(uDrop2, vUv, aspectVec, luz);
    float lago = smoothstep(0.66, 0.72, vUv.y) * lockMask;

    vec2 sampleUv = uv - radialDir * wave + waterOffset + gotas * lago;

    float disp = 0.0065 * ringEnv;
    vec3 cBase = sampleBlur(sampleUv, blurAmt);
    vec3 col = cBase;
    if (disp > 0.0004) {
        float rCh = sampleBlur(sampleUv + radialDir * disp, blurAmt * 0.6).r;
        float bCh = sampleBlur(sampleUv - radialDir * disp, blurAmt * 0.6).b;
        col = vec3(mix(cBase.r, rCh, 0.7), cBase.g, mix(cBase.b, bCh, 0.85));
    }

    float crest = max(0.0, w1 * w2) * waterMask;
    col += adaptiveTint * crest * mix(0.06, 0.085, uDark);

    col += adaptiveTint * luz * lago * mix(0.16, 0.26, uDark);

    float glint = exp(-pow(max(0.0001, abs(ringDelta) / 0.032), 1.8)) * uPulse;
    col += adaptiveTint * glint * mix(0.24, 0.36, uDark);

    float lockShade = lockMask * smoothstep(0.25, 1.05, centerDist) * mix(0.08, 0.22, uDark);
    col *= (1.0 - lockShade);
    float clockVeil = lockMask * smoothstep(0.62, 0.04, vUv.y) * mix(0.20, 0.24, uDark); // de día, azul de cielo: la hora es blanca
    col = mix(col, mix(vec3(0.10, 0.26, 0.50), vec3(0.04, 0.07, 0.13), uDark), clockVeil);
    col *= (1.0 - uDim);

    vec3 bootBg = mix(vec3(0.81, 0.88, 0.96), vec3(0.043, 0.071, 0.125), uDark);
    col = mix(bootBg, col, smoothstep(0.0, 1.0, uBoot));

    // interior del anillo transparente: debajo está el escritorio; el destello sigue visible sobre él
    float alpha = mix(1.0, max(outsideMask, clamp(glint * 0.55, 0.0, 1.0)), uReveal);
    fragColor = vec4(clamp(col, 0.0, 1.0) * alpha, alpha) * qt_Opacity;
}
