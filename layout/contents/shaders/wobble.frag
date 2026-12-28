#version 440
layout(location = 0) in vec2 uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    mat4 dx;
    mat4 dy;
    vec2 size;
    float qt_Opacity;
};
layout(binding = 1) uniform sampler2D source;

void main() {
    // Fades out within one pixel beyond the edge.
    vec2 beyond = max(max(-uv, uv - 1.0) * size, 0.0);
    float edge = clamp(1.0 - max(beyond.x, beyond.y), 0.0, 1.0);
    fragColor = texture(source, clamp(uv, 0.0, 1.0)) * edge * qt_Opacity;
}
