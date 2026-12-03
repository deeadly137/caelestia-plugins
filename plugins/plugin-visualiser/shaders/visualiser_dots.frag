#version 440
// From vacuited's shell (https://github.com/vacuited/shell, GPL-3.0),
// plugin/src/Caelestia/Components/shaders. Changed for a QML ShaderEffect: the bar data comes from
// uniforms instead of a data texture, and the block drops the C++ material's padding.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;


layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 dims;
    vec4 params0;
    vec4 params1;
    vec4 params2;
    vec4 styleOpts;
    vec4 primaryColor;
    vec4 secondaryColor;
    vec4 accentColor;
    // Per-bar data, four bars per vec4: displayed value, peak, spark. Set from QML properties of
    // the same names (a ShaderEffect cannot bind arrays or build a data texture).
    vec4 bv0;
    vec4 bv1;
    vec4 bv2;
    vec4 bv3;
    vec4 bv4;
    vec4 bv5;
    vec4 bv6;
    vec4 bv7;
    vec4 bv8;
    vec4 bv9;
    vec4 bv10;
    vec4 bv11;
    vec4 bv12;
    vec4 bv13;
    vec4 bv14;
    vec4 bv15;
    vec4 bp0;
    vec4 bp1;
    vec4 bp2;
    vec4 bp3;
    vec4 bp4;
    vec4 bp5;
    vec4 bp6;
    vec4 bp7;
    vec4 bp8;
    vec4 bp9;
    vec4 bp10;
    vec4 bp11;
    vec4 bp12;
    vec4 bp13;
    vec4 bp14;
    vec4 bp15;
    vec4 bs0;
    vec4 bs1;
    vec4 bs2;
    vec4 bs3;
    vec4 bs4;
    vec4 bs5;
    vec4 bs6;
    vec4 bs7;
    vec4 bs8;
    vec4 bs9;
    vec4 bs10;
    vec4 bs11;
    vec4 bs12;
    vec4 bs13;
    vec4 bs14;
    vec4 bs15;
};

float barComponent(vec4 v, int c) {
    return c == 0 ? v.x : (c == 1 ? v.y : (c == 2 ? v.z : v.w));
}

vec4 sampleData(int i, int barCount) {
    int ci = clamp(i, 0, min(max(barCount - 1, 0), 63));
    int slot = ci / 4;
    int c = ci - slot * 4;
    vec4 vals[16] = vec4[16](bv0, bv1, bv2, bv3, bv4, bv5, bv6, bv7, bv8, bv9, bv10, bv11, bv12, bv13, bv14, bv15);
    vec4 peaks[16] = vec4[16](bp0, bp1, bp2, bp3, bp4, bp5, bp6, bp7, bp8, bp9, bp10, bp11, bp12, bp13, bp14, bp15);
    vec4 sparks[16] = vec4[16](bs0, bs1, bs2, bs3, bs4, bs5, bs6, bs7, bs8, bs9, bs10, bs11, bs12, bs13, bs14, bs15);
    return vec4(clamp(barComponent(vals[slot], c), 0.0, 1.0), clamp(barComponent(peaks[slot], c), 0.0, 1.0), clamp(barComponent(sparks[slot], c), 0.0, 1.0), 1.0);
}

vec3 evalGradient(float uFreq, float hNorm, float ampVal) {
    int mode = int(params2.x + 0.5);
    vec3 c1 = primaryColor.rgb;
    vec3 c2 = secondaryColor.rgb;
    vec3 c3 = accentColor.rgb;
    if (mode == 1) {
        return mix(c2, c1, clamp(hNorm, 0.0, 1.0));
    }
    if (mode == 2) {
        return mix(c1, c2, clamp(uFreq, 0.0, 1.0));
    }
    if (mode == 3) {
        vec3 mid = mix(c2, c1, smoothstep(0.0, 0.65, ampVal));
        return mix(mid, c3, smoothstep(0.55, 1.0, ampVal));
    }
    float t = clamp(mix(uFreq, hNorm, 0.4), 0.0, 1.0);
    return t < 0.5 ? mix(c1, c2, t * 2.0) : mix(c2, c3, (t - 0.5) * 2.0);
}

void main() {
    float w = dims.x;
    float h = dims.y;
    int barCount = int(params0.x + 0.5);
    if (qt_Opacity <= 0.001 || barCount <= 0 || w <= 0.0 || h <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    float px = qt_TexCoord0.x * w;
    float py = qt_TexCoord0.y * h;
    float dpr = max(dims.z, 1.0);
    float time = dims.w;
    float heightScale = params0.w;
    int edge = int(params1.x + 0.5);
    bool isFull = params1.y > 0.5;
    bool mirrored = params1.z > 0.5;
    float splitGap = params1.w;
    float glowAmt = params2.y;
    float beatEnergy = params2.z;
    float idleFactor = params2.w;
    float dotScale = clamp(styleOpts.x, 0.4, 2.5);
    bool showTrails = styleOpts.y > 0.5;

    float spanPos = px;
    float spanLen = w;
    float distEdge = h - py;
    float orthoLen = h;
    if (edge == 1) {
        distEdge = py;
    } else if (edge == 2) {
        spanPos = py;
        spanLen = h;
        distEdge = px;
        orthoLen = w;
    } else if (edge == 3) {
        spanPos = py;
        spanLen = h;
        distEdge = w - px;
        orthoLen = w;
    } else if (edge == 4) {
        distEdge = mirrored ? abs(py - h * 0.5) : (h * 0.5 - py);
    }

    float maxReach = orthoLen * heightScale;
    float localOrtho = distEdge;
    if (mirrored && edge != 4) {
        float baseline = maxReach * 0.5;
        localOrtho = abs(distEdge - baseline);
        maxReach = baseline;
    } else if (mirrored && edge == 4) {
        maxReach *= 0.5;
    }

    if (localOrtho > maxReach + 36.0 || localOrtho < -36.0) {
        fragColor = vec4(0.0);
        return;
    }

    float groupOffset = 0.0;
    float groupWidth = spanLen;
    bool reverse = false;
    if (!isFull) {
        float wingW = spanLen * (1.0 - splitGap) * 0.5;
        if (spanPos < wingW) {
            groupOffset = 0.0;
            groupWidth = wingW;
            reverse = true;
        } else if (spanPos >= spanLen - wingW) {
            groupOffset = spanLen - wingW;
            groupWidth = wingW;
            reverse = false;
        } else {
            fragColor = vec4(0.0);
            return;
        }
    }

    float slotWidth = groupWidth / float(barCount);
    float localX = spanPos - groupOffset;
    int centerIdx = clamp(int(floor(localX / slotWidth)), 0, barCount - 1);

    float dotRadiusBase = clamp(slotWidth * 0.32 * dotScale, 2.5, max(5.0, slotWidth * 0.48));
    vec3 accumRgb = vec3(0.0);
    float accumAlpha = 0.0;

    float baseAA = smoothstep(-1.0 / dpr, 0.0, localOrtho);
    float negHaloFade = smoothstep(-36.0, 0.0, localOrtho);

    // Sample neighboring slots so large glowing orbs never clip at slot edges
    for (int offset = -1; offset <= 1; ++offset) {
        int i = centerIdx + offset;
        if (i < 0 || i >= barCount)
            continue;

        int valueIndex = reverse ? (barCount - 1 - i) : i;
        float uFreq = float(valueIndex) / float(max(barCount - 1, 1));
        vec4 s = sampleData(valueIndex, barCount);

        float firefly = 0.06 + 0.05 * sin(uFreq * 11.0 + time * 1.6) + 0.03 * cos(uFreq * 23.0 - time * 2.1);
        float val = mix(s.r, max(s.r, firefly), idleFactor);
        float peakVal = mix(s.g, max(s.g, val + 0.02), idleFactor);

        float cx = groupOffset + (float(i) + 0.5) * slotWidth;
        float mainY = max(dotRadiusBase + 2.0, val * (1.0 + 0.08 * beatEnergy) * maxReach);
        float peakY = max(mainY, peakVal * maxReach);

        float mainR = dotRadiusBase * (0.85 + 0.35 * val + 0.2 * beatEnergy);
        float distMain = length(vec2(spanPos - cx, localOrtho - mainY)) - mainR;
        float mainDot = clamp(0.5 - distMain * dpr, 0.0, 1.0) * baseAA;
        float mainHalo = glowAmt > 0.01 ? exp(-max(distMain, 0.0) / (4.0 + 14.0 * glowAmt)) * glowAmt * (0.35 + 0.55 * val) * negHaloFade : 0.0;

        float peakR = mainR * 0.58;
        float distPeak = length(vec2(spanPos - cx, localOrtho - peakY)) - peakR;
        float peakDot = clamp(0.5 - distPeak * dpr, 0.0, 1.0) * 0.85 * baseAA;

        float trail = 0.0;
        if (showTrails && localOrtho > 0.0 && localOrtho < mainY) {
            float dx = abs(spanPos - cx);
            float trailW = mainR * 0.42;
            float radial = 1.0 - smoothstep(0.0, max(trailW, 0.001), dx);
            float vertFade = clamp(localOrtho / max(mainY, 1.0), 0.0, 1.0);
            trail = radial * vertFade * vertFade * 0.28;
        }

        float hNorm = clamp(localOrtho / max(maxReach, 1.0), 0.0, 1.0);
        vec3 col = evalGradient(uFreq, hNorm, val);

        float contribMain = max(mainDot, mainHalo) + trail;
        accumRgb += col * contribMain + accentColor.rgb * peakDot;
        accumAlpha = clamp(accumAlpha + contribMain + peakDot * 0.85, 0.0, 1.0);
    }

    float baseA = max(primaryColor.a, max(secondaryColor.a, accentColor.a));
    float outAlpha = clamp(accumAlpha * baseA, 0.0, 1.0);
    vec3 outRgb = accumAlpha > 0.001 ? clamp(accumRgb / max(accumAlpha, 1.0), 0.0, 1.0) : primaryColor.rgb;
    fragColor = vec4(outRgb * outAlpha, outAlpha) * qt_Opacity;
}
