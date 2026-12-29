shader_type spatial;
render_mode cull_disabled;

// The net and the rectangle on the backboard share this surface in v1196/7.
// Pin the top knots and restrict deformation to the strings below the ring.
uniform float age = 1.0;
uniform float strength = 1.0;
uniform vec3 cord : source_color = vec3(.975,.98,.97);

void vertex() {
    float depth = clamp((3.027 - VERTEX.y)/.402, 0.0, 1.0);
    float loose = depth*smoothstep(1.246,1.335,VERTEX.z);
    float t = max(0.0,age-.058*depth);
    float impulse = smoothstep(0.0,.071,t)*exp(-5.3*t)*(1.0-smoothstep(.69,.89,t))*strength;
    vec2 radial = VERTEX.xz-vec2(0.0,1.575);
    VERTEX.xz += loose*impulse*(radial*(.44*cos(t*21.0-1.7))+vec2(.023,-.127)*sin(t*18.4));
    VERTEX.y -= loose*impulse*.128*sin(t*17.5);
}
void fragment() {
    ALBEDO = cord;
    ROUGHNESS = .88;
    SPECULAR = .17;
}
