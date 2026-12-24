#version 440

// Números de cristal y borde de las letras (components/GlassText.qml). Se dibuja una sola vez por cambio de
// texto: canto iluminado desde arriba a la izquierda, interior translúcido, borde de color y sombra suave.
// Se compila con: /usr/lib/qt6/bin/qsb --qt6 -o cristal.frag.qsb cristal.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 uPx;        // un píxel lógico en coordenadas de la textura
    float uWidth;    // ancho del canto, en píxeles
    float uFill;     // opacidad del interior (1 = sólido)
    float uRim;      // fuerza del canto iluminado (0 = sin cristal)
    float uShadow;   // sombra bajo las letras
    vec4 uInk;       // color de las letras
    vec4 uLight;     // color del canto
    vec4 uEdge;      // borde por fuera (alfa 0 = sin borde)
};

layout(binding = 1) uniform sampler2D source;

float a(vec2 uv) { return texture(source, uv).a; }

void main() {
    vec2 uv = qt_TexCoord0;
    float c = a(uv), avg = 0.0, far = 0.0, sh = 0.0;
    vec2 g = vec2(0.0);
    for (int i = 0; i < 16; i++) {
        float t = 6.2831853 * float(i) / 16.0;
        vec2 d = vec2(cos(t), sin(t));
        float s = a(uv + d * uWidth * uPx);
        avg += s; g += d * s;
        far = max(far, s);
        if (uShadow > 0.0) sh += a(uv + (d * uWidth * 2.2 - vec2(0.0, uWidth * 0.8)) * uPx) + a(uv + (d * uWidth * 1.1 - vec2(0.0, uWidth * 0.8)) * uPx);
    }
    avg /= 16.0;
    float inner = c * smoothstep(0.0, 0.55, 1.0 - avg);
    float len = length(g);
    float light = len > 0.01 ? 0.5 + 0.5 * dot(-g / len, normalize(vec2(-0.55, -0.85))) : 0.5;
    float rim = inner * mix(0.5, 1.0, light * light) * uRim;
    float body = c * uFill * mix(1.0, mix(1.25, 0.8, uv.y), step(0.001, uRim));
    float ta = clamp(body + rim * (1.0 - body), 0.0, 1.0);
    // el lado que no recibe luz se oscurece: así el cristal se distingue también sobre un fondo blanco
    vec3 canto = mix(uInk.rgb * 0.18 + vec3(0.03, 0.06, 0.12), uLight.rgb, smoothstep(0.12, 0.62, light));
    vec3 col = mix(uInk.rgb, canto, clamp(rim * 1.6, 0.0, 1.0));
    vec4 res = vec4(col, 1.0) * ta;
    res += vec4(uEdge.rgb, 1.0) * (far * uEdge.a * (1.0 - c)) * (1.0 - res.a);
    res += vec4(0.04, 0.09, 0.19, 1.0) * (sh / 32.0 * uShadow * (1.0 - c)) * (1.0 - res.a);
    fragColor = res * qt_Opacity;
}
