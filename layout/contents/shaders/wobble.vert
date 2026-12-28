#version 440
// Bends a tile. dx and dy hold how far each of 4x4 control points is away from
// its place, the surface between them is a bicubic Bezier patch.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 uv;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    mat4 dx;
    mat4 dy;
    vec2 size;
    float qt_Opacity;
};
const float pad = 2.0;  // transparent rim, keeps bent edges smooth

vec4 bernstein(float t) {
    float s = 1.0 - t;
    return vec4(s * s * s, 3.0 * t * s * s, 3.0 * t * t * s, t * t * t);
}

void main() {
    vec2 pos = qt_Vertex.xy / size * (size + 2.0 * pad) - pad;
    uv = pos / size;
    vec4 bu = bernstein(clamp(uv.x, 0.0, 1.0)), bv = bernstein(clamp(uv.y, 0.0, 1.0));
    pos += vec2(dot(bu, dx * bv), dot(bu, dy * bv));
    gl_Position = qt_Matrix * vec4(pos, 0.0, 1.0);
}
