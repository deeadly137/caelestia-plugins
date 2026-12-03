#version 440
// From vacuited's shell (https://github.com/vacuited/shell, GPL-3.0),
// plugin/src/Caelestia/Components/shaders. Changed for a QML ShaderEffect: the bar data comes from
// uniforms instead of a data texture, and the block drops the C++ material's padding.

layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;

layout(location = 0) out vec2 qt_TexCoord0;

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

void main() {
    gl_Position = qt_Matrix * qt_Vertex;
    qt_TexCoord0 = qt_MultiTexCoord0;
}
