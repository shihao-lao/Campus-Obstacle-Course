shader_type spatial;
render_mode cull_disabled;
uniform vec3 cord = vec3(.69,.73,.73);

// The panel's local metres give a consistent 12 cm mesh on the back, sides and roof.
varying vec2 extent;
void vertex() {
    extent = vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
}
void fragment() {
    vec2 uv = UV * extent / .12;
    vec2 dist = abs(fract(uv)-.5);
    vec2 aa = max(fwidth(uv),vec2(0.001));
    vec2 line = 1.0 - smoothstep(vec2(0.008),vec2(0.016)+aa*.45,dist);
    float strand = max(line.x,line.y)*(1.0-smoothstep(.45,1.,max(aa.x,aa.y)));
    ALBEDO = cord;
    ROUGHNESS = .94;
    ALPHA = strand;
    ALPHA_SCISSOR_THRESHOLD = .4;
}

