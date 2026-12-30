#version 300 es
precision highp float;
in vec2 v_texcoord;
layout(location = 0) out vec4 fragColor;
uniform sampler2D tex;
void main() {
    vec2 size = vec2(1650.0, 1200.0);
    vec2 pixel = clamp(v_texcoord * size, vec2(0.5), size - 0.5);
    fragColor = texture(tex, pixel / vec2(2880.0, 1800.0));
}
