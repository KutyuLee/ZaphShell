#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uTrace;
    float uSweep;
    float uFill;
    float uHasDesktop;
    vec4 uBounds;
    vec2 uBoxSize;
    vec2 uTexSize;
};

layout(binding = 1) uniform sampler2D uEdgesTex;
layout(binding = 2) uniform sampler2D uMaskTex;
layout(binding = 3) uniform sampler2D uDesktopTex;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;

float ringDist(float a, float b) {
    float d = abs(a - b);
    return min(d, 1.0 - d);
}

float localTracePhase(vec2 uv, vec2 center, float angleOffset) {
    vec2 d = uv - center;
    float ang = atan(d.y, d.x);
    return fract((ang + angleOffset) / TAU);
}

float udRoundBox(vec2 p, vec2 b, float r) {
    return length(max(abs(p) - b + r, 0.0)) - r;
}

vec2 cornerNormal(vec2 p, vec2 b, float r, vec2 fallback) {
    vec2 q = abs(p) - b + r;
    vec2 m = max(q, 0.0);
    float l = length(m);
    if (l <= 0.0) return fallback;
    float w = smoothstep(0.0, max(r * 0.5, 1.0), min(m.x, m.y));
    if (w <= 0.0) return fallback;
    vec2 s = vec2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0);
    return normalize(mix(fallback, s * (m / l), w));
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec3 edges = texture(uEdgesTex, uv).rgb;
    float glassMask = texture(uMaskTex, uv).a;

    float outerRim = edges.r;
    float innerLine = edges.g;
    float softBloom = edges.b;

    float trace = clamp(uTrace, 0.0, 1.0);
    float sweep = clamp(uSweep, 0.0, 1.0);
    float fill = clamp(uFill, 0.0, 1.0);

    // 1. Outer Squircle Rim Trace (starts at top-left corner, races clockwise around perimeter)
    vec2 p = uv - vec2(0.5);
    float rimAngle = fract((atan(p.y, p.x) + 2.3561945) / TAU);
    float rimHead = trace * 1.08;
    float rimReveal = 1.0 - smoothstep(rimHead - 0.075, rimHead + 0.008, rimAngle);
    if (trace >= 0.995) rimReveal = 1.0;
    float rimTip = exp(-pow(abs(rimAngle - min(rimHead, 1.0)) / 0.042, 2.0)) * smoothstep(0.0, 0.08, trace) * smoothstep(1.0, 0.88, trace);

    // 2. Center Divider Bar Trace
    float isDivider = 1.0 - smoothstep(0.028, 0.044, abs(uv.y - 0.5));
    float divT = clamp((uv.x - 0.10) / 0.80, 0.0, 1.0);
    float divHeadL = clamp((trace - 0.06) / 0.78, 0.0, 1.0) * 1.06;
    float divRevealL = 1.0 - smoothstep(divHeadL - 0.08, divHeadL + 0.01, divT);
    float divTip = exp(-pow(abs(divT - min(divHeadL, 1.0)) / 0.05, 2.0)) * smoothstep(0.05, 0.14, trace) * smoothstep(0.92, 0.78, trace);

    // 3. Inner Figures & Leaves Trace
    float isTop = step(uv.y, 0.5);
    float phase = 0.0;
    if (isTop > 0.5) {
        phase = (uv.x < 0.36)
            ? localTracePhase(uv, vec2(0.25, 0.36), 1.9)
            : localTracePhase(uv, vec2(0.58, 0.29), 2.4);
    } else {
        phase = (uv.x > 0.64)
            ? localTracePhase(uv, vec2(0.75, 0.64), -1.2)
            : localTracePhase(uv, vec2(0.42, 0.71), -0.7);
    }
    float arcPhase = fract(phase * 2.0);
    float figHead = clamp((trace - 0.04) / 0.88, 0.0, 1.0) * 1.08;
    float figReveal = 1.0 - smoothstep(figHead - 0.12, figHead + 0.015, arcPhase);
    if (trace >= 0.995) figReveal = 1.0;
    float figTip = exp(-pow(abs(arcPhase - min(figHead, 1.0)) / 0.065, 2.0)) * smoothstep(0.04, 0.16, trace) * smoothstep(0.98, 0.84, trace);

    float innerReveal = mix(figReveal, divRevealL, isDivider);
    float innerTip = mix(figTip, divTip, isDivider);

    // 4. Perimeter & Interior Specular Rim Light Sweep
    float sweepEnv = sin(sweep * PI);
    float sweepAngle = fract(sweep * 1.15);
    float rimComet = exp(-pow(ringDist(rimAngle, sweepAngle) / 0.085, 2.0)) * sweepEnv;
    float diagPos = (uv.x * 0.72 + uv.y * 0.28);
    float sweepDiag = mix(-0.18, 1.18, sweep);
    float innerWave = exp(-pow((diagPos - sweepDiag) / 0.13, 2.0)) * sweepEnv;

    // 5. Settle trace outlines cleanly into ZaphShell's transparent Liquid Glass Fresnel rim
    float settleT = smoothstep(0.18, 1.0, fill);
    float rimSettle   = mix(1.0, 0.0, settleT);
    float innerSettle = mix(1.0, 0.0, settleT);
    float bloomSettle = mix(1.0, 0.0, settleT);

    float rimStroke = outerRim * rimReveal;
    float innerStroke = innerLine * innerReveal;

    float localReveal = clamp(max(rimReveal * smoothstep(0.32, 0.48, max(abs(p.x), abs(p.y))), innerReveal * (1.0 - smoothstep(0.38, 0.48, max(abs(p.x), abs(p.y))))), 0.0, 1.0);
    float bloomMask = mix(localReveal, 1.0, smoothstep(0.75, 1.0, trace));

    float coreEnergy = rimStroke * (0.90 * rimSettle + rimTip * 1.15 + rimComet * 1.35)
                     + innerStroke * (0.86 * innerSettle + innerTip * 0.95 + innerWave * 1.10);
    float haloEnergy = softBloom * bloomMask * (0.42 * bloomSettle + rimTip * 0.65 + innerTip * 0.45 + (rimComet + innerWave) * 0.55);

    vec3 pureWhite = vec3(1.00, 1.00, 1.00);
    vec3 coolSilver = vec3(0.86, 0.92, 1.00);

    vec3 traceRgb = pureWhite * coreEnergy + coolSilver * haloEnergy;
    float traceAlpha = clamp(max(rimStroke * rimSettle, innerStroke * innerSettle) + (rimComet * outerRim + innerWave * innerLine) * 0.9 + haloEnergy * 0.85, 0.0, 1.0);

    // 6. Authentic Transparent Liquid Glass (same SDF bevel refraction, chromatic dispersion, Vogel frost & Fresnel rim as liquid_glass.frag)
    float glassFill = smoothstep(0.0, 1.0, fill);
    vec3 glassPremul = vec3(0.0);
    float glassAlpha = 0.0;

    if (glassFill > 0.002 && glassMask > 0.002) {
        // Exact squircle bounds inside the 512x512 icon (32..480 -> 448/512 = 0.875)
        vec2 cardSize = uBoxSize * 0.875;
        vec2 p_px = p * uBoxSize;
        vec2 b_px = 0.5 * cardSize;
        float r = cardSize.x * 0.245;

        float dmask = udRoundBox(p_px, b_px, r);
        float dIn = max(0.0, -dmask);
        float bevel_px = clamp(0.18 * min(cardSize.x, cardSize.y), 7.0, 18.0);
        float edge = 1.0 - smoothstep(0.0, bevel_px, dIn);

        vec2 gradApprox = vec2(
            udRoundBox(p_px + vec2(0.5, 0.0), b_px, r) - udRoundBox(p_px - vec2(0.5, 0.0), b_px, r),
            udRoundBox(p_px + vec2(0.0, 0.5), b_px, r) - udRoundBox(p_px - vec2(0.0, 0.5), b_px, r)
        );
        vec2 fallbackDir = length(gradApprox) > 0.0001 ? normalize(gradApprox) : normalize(p + vec2(0.00001));
        vec2 refractDir = cornerNormal(p_px, b_px, r, fallbackDir);

        // Dual-diagonal Fresnel specular rim matching ZaphShell liquid_glass.frag
        float bevelBand = smoothstep(0.48, 0.99, edge);
        float lightAngle = pow(abs(dot(refractDir, normalize(vec2(-0.70, -0.71)))), 2.1);
        float rimHair = smoothstep(-1.8, -0.25, dmask) * smoothstep(1.2, -0.2, dmask);
        float fresnelRim = bevelBand * lightAngle * 0.26 + rimHair * (0.14 + 0.44 * lightAngle);
        float specGlow = smoothstep(0.72, 0.0, distance(uv, vec2(0.24, 0.20))) * 0.11;

        if (uHasDesktop > 0.5) {
            float offsetPxMag = edge * 10.0 + (edge * edge) * 6.0;
            float centreBlend = smoothstep(0.06, 0.88, edge);
            vec2 texel = 1.0 / max(vec2(1.0), uTexSize);
            vec2 offset = -refractDir * offsetPxMag * centreBlend * texel;

            vec2 mapped = uBounds.xy + uv * uBounds.zw;
            vec2 sampleUV = clamp(mapped + offset, vec2(0.001), vec2(0.999));
            vec2 chroma = offset * 0.04;

            // 20-tap Vogel-disk optical frost blur + subtle chromatic dispersion
            float blurRad = 3.8;
            vec3 sum = vec3(0.0);
            const int SAMPLES = 20;
            for (int i = 0; i < SAMPLES; ++i) {
                float fi = float(i) + 0.5;
                float ang = fi * 2.3999632;
                float dist = sqrt(fi / float(SAMPLES)) * blurRad;
                vec2 foff = vec2(cos(ang), sin(ang)) * texel * dist;
                sum.r += texture(uDesktopTex, clamp(sampleUV + foff - chroma, 0.001, 0.999)).r;
                sum.g += texture(uDesktopTex, clamp(sampleUV + foff, 0.001, 0.999)).g;
                sum.b += texture(uDesktopTex, clamp(sampleUV + foff + chroma, 0.001, 0.999)).b;
            }
            vec3 refrCol = sum / float(SAMPLES);

            // Crystal-clear Liquid Glass treatment (matches ZaphShell's bars & panels, never opaque chrome)
            float bgLum = dot(refrCol, vec3(0.2126, 0.7152, 0.0722));
            float brightBg = smoothstep(0.45, 0.92, bgLum);
            vec3 glassBase = mix(refrCol * mix(1.06, 0.68, brightBg), vec3(0.92, 0.96, 1.00), mix(0.14, 0.06, brightBg));
            // Subtle crisp cutout wall catchlight along the inner edge (very restrained so emblem stays razor sharp)
            float cutoutLip = innerLine * 0.09;
            vec3 glassRgb = clamp(glassBase + vec3(specGlow) + pureWhite * (fresnelRim + cutoutLip), 0.0, 1.0);

            glassAlpha = glassMask * glassFill;
            glassPremul = glassRgb * glassAlpha;
        } else {
            // Fallback translucent glass when desktop capture isn't ready
            vec3 fallbackRgb = clamp(vec3(0.86, 0.91, 0.98) * (0.20 + specGlow) + pureWhite * fresnelRim, 0.0, 1.0);
            glassAlpha = glassMask * glassFill * clamp(0.26 + fresnelRim * 0.75, 0.0, 0.85);
            glassPremul = fallbackRgb * glassFill;
        }

        // Specular sweep sheen across the materializing glass body
        float glassSheen = (innerWave * 0.24 + rimComet * outerRim * 0.40) * glassAlpha * (1.0 - smoothstep(0.75, 1.0, fill));
        glassPremul += pureWhite * glassSheen;
    }

    // Composite Liquid Glass body + luminous intro trace/sweep
    vec3 finalRgb = clamp(glassPremul + traceRgb * (1.0 - glassAlpha * 0.15), 0.0, 1.0);
    float finalAlpha = clamp(max(glassAlpha, traceAlpha), 0.0, 1.0);

    fragColor = vec4(finalRgb * qt_Opacity, finalAlpha * qt_Opacity);
}
