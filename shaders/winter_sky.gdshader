shader_type sky;

// The three stops and the solar azimuth follow the original winter sky in v013.
uniform vec3 zenith = vec3(0.088, 0.277, 0.69);
uniform vec3 mid_sky = vec3(0.48, 0.695, 0.98);
uniform vec3 horizon = vec3(0.88, 0.89, 0.93);
uniform vec3 ground = vec3(0.24, 0.255, 0.25);

void sky() {
    float t = clamp((0.65 - EYEDIR.y) / 0.90, 0.0, 1.0);
    vec3 value = t < 0.65 ? mix(zenith, mid_sky, t/0.65) : mix(mid_sky, horizon, (t-0.65)/0.35);
    value = mix(value, ground, smoothstep(0.0, 0.39, -EYEDIR.y));
    float sun = max(dot(EYEDIR, normalize(vec3(-0.28769,0.89267,0.34694))),0.0);
    value += vec3(1.0,0.88,0.72) * (0.12 * pow(sun, 18.0) + 0.5 * pow(sun, 420.0)
             + 6.0 * smoothstep(0.99997, 0.99999, sun));
    COLOR = value * (AT_CUBEMAP_PASS ? .78 : 1.09);
}

