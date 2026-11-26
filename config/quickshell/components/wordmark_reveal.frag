#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uReveal;
    float uColorMix;
    float uLeftEdge;
};

layout(binding = 1) uniform sampler2D uWhiteTex;
layout(binding = 2) uniform sampler2D uColorTex;
layout(binding = 3) uniform sampler2D uEdgesTex;

void main() {
    vec2 uv = qt_TexCoord0;

    float reveal = clamp(uReveal, 0.0, 1.0);
    float cMix = clamp(uColorMix, 0.0, 1.0);

    // 1. Feathered liquid reveal curtain (replaces hard guillotine clip)
    float curtainHead = mix(-0.08, 1.24, reveal);
    float curtainMask = 1.0 - smoothstep(curtainHead - 0.36, curtainHead + 0.06, uv.x);
    if (reveal >= 0.998) curtainMask = 1.0;

    // Soft feather right at the icon's squircle right edge while emerging
    float edgeFeather = smoothstep(uLeftEdge - 0.01, uLeftEdge + 0.065, uv.x);
    float revealAlpha = curtainMask * mix(edgeFeather, 1.0, smoothstep(0.82, 1.0, reveal));

    // 2. Subtle optical focus-blur that sharpens to razor crispness as each letter settles
    float blurRadius = ((1.0 - curtainMask) * 0.0065 + (1.0 - reveal) * 0.0022);
    vec4 wCenter = texture(uWhiteTex, uv);
    vec4 wSample = wCenter;
    if (blurRadius > 0.0004) {
        vec4 wL = texture(uWhiteTex, uv - vec2(blurRadius, 0.0));
        vec4 wR = texture(uWhiteTex, uv + vec2(blurRadius, 0.0));
        wSample = wCenter * 0.54 + (wL + wR) * 0.23;
    }

    vec4 cSample = texture(uColorTex, uv);
    vec3 edges = texture(uEdgesTex, uv).rgb;
    float rimContour = edges.r;
    float tightBloom = edges.g;
    float softHalo = edges.b;

    // 3. Color region masks: Za (emerald) & ph (crimson) only — Shell stays untouched white
    float isRed = smoothstep(0.252, 0.264, uv.x);
    float isColorRegion = 1.0 - smoothstep(0.460, 0.478, uv.x);

    // Base fill smoothly crossfades from frosted white to rich colored gradient (zero glyph shift)
    vec4 baseCol = mix(wSample, cSample, cMix);

    // 4. Logo-style luminous colored contour glow ONLY on Za (emerald) & ph (crimson)
    vec3 greenRimCore = vec3(0.76, 1.00, 0.84);
    vec3 greenHaloCol = vec3(0.20, 0.88, 0.44);
    vec3 redRimCore   = vec3(1.00, 0.74, 0.70);
    vec3 redHaloCol   = vec3(0.98, 0.24, 0.20);

    vec3 rimCoreCol = mix(greenRimCore, redRimCore, isRed);
    vec3 haloCol    = mix(greenHaloCol, redHaloCol, isRed);

    float colorRimEnergy   = rimContour * isColorRegion * cMix * 1.15;
    float colorBloomEnergy = tightBloom * isColorRegion * cMix * 0.68;
    float colorHaloEnergy  = softHalo   * isColorRegion * cMix * 0.16;

    vec3 glowRgb = rimCoreCol * colorRimEnergy
                 + haloCol * (colorBloomEnergy + colorHaloEnergy);

    float glowAlpha = clamp(colorRimEnergy * 0.85 + colorBloomEnergy * 0.75 + colorHaloEnergy * 0.55, 0.0, 1.0);

    // Composite base letter fill + colored contour glow, all smoothly gated by revealAlpha
    vec3 outRgb = clamp(baseCol.rgb + glowRgb * (1.0 - baseCol.a * 0.22), 0.0, 1.0) * revealAlpha;
    float outAlpha = clamp(max(baseCol.a, glowAlpha), 0.0, 1.0) * revealAlpha;

    fragColor = vec4(outRgb * qt_Opacity, outAlpha * qt_Opacity);
}
