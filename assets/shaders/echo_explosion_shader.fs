#version 330

in vec2 fragTexCoord;
in vec4 fragColor;

uniform sampler2D texture0;

out vec4 finalColor;

void main()
{
    float u_intensity = 0.1;

    vec2 uv = fragTexCoord;

    float offset = 0.004 * u_intensity;
    float r = texture(texture0, uv + vec2(offset, 0.0)).r;
    float g = texture(texture0, uv).g;
    float b = texture(texture0, uv - vec2(offset, 0.0)).b;
    vec3 color = vec3(r, g, b);

    float screen_dist = length(uv - vec2(0.5));
    float vignette = smoothstep(0.35, 0.85, screen_dist) * (u_intensity * 0.5);
    color = mix(color, vec3(0.02, 0.05, 0.12), vignette);

    finalColor = vec4(color, 1.0) * fragColor;
}