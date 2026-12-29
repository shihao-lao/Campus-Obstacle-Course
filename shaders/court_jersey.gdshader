shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 team : source_color = vec3(0.04,0.57,0.5);
uniform vec3 trim : source_color = vec3(0.86,1.,0.94);
uniform int number = 1;
uniform sampler2D folds : hint_normal, filter_linear_mipmap_anisotropic;

// The two islands of Kai's CarbonTee. Distance-field ink stays on the
// skinned shirt when the shoulder, spine and elbow move independently.
float bar(vec2 p, vec2 a, vec2 b, float width) {
    vec2 d=b-a;
    vec2 v=p-a;
    return length(v-d*clamp(dot(v,d)/dot(d,d),0.,1.))-width;
}
float glyph(vec2 p) {
    p.x += p.y*.1;
    if (number==1) {
        float ink=bar(p,vec2(.04,-.39),vec2(.04,.4),.104);
        return min(ink,bar(p,vec2(-.17,-.25),vec2(.04,-.4),.09));
    }
    float ink=bar(p,vec2(-.21,-.39),vec2(.19,-.39),.099);
    ink=min(ink,bar(p,vec2(-.17,0.),vec2(.18,0.),.09));
    ink=min(ink,bar(p,vec2(-.2,.39),vec2(.2,.39),.099));
    ink=min(ink,bar(p,vec2(.21,-.34),vec2(.21,-.04),.096));
    float leg=number==2 ? -.21 : .21;
    return min(ink,bar(p,vec2(leg,.04),vec2(leg,.35),.096));
}
void fragment() {
    bool back=UV.x>.36;
    vec2 uv=UV-(back ? vec2(.537,.216) : vec2(.179,.221));
    float scale=back ? .129 : .093;
    float aa=clamp(fwidth(UV.y),.0003,.007);
    vec3 cloth=team;
    float lateral=abs(uv.x);
    // Tonal shoulder panels and narrow piping along the hem.
    float shoulder=uv.y-.45*lateral+.128;
    cloth*=1.-.29*(1.-smoothstep(-aa,aa,shoulder));
    float accent=min(abs(shoulder),abs(uv.y-.126));
    float line=1.-smoothstep(.0011,.0024+aa,accent);
    cloth=mix(cloth,trim,line*.91);
    float mark=glyph(uv/scale)*scale;
    float edge=1.-smoothstep(.0008,.0035+aa,mark);
    cloth=mix(cloth,team*.29,edge);
    cloth=mix(cloth,trim,1.-smoothstep(-aa,aa,mark));
    float band=bar(uv,vec2(-.033,-.079),vec2(.033,-.079),.002);
    cloth=mix(cloth,trim,1.-smoothstep(-aa,aa,band));
    ALBEDO=cloth;
    NORMAL_MAP=texture(folds,UV).rgb;
    NORMAL_MAP_DEPTH=.84;
    ROUGHNESS=.86;
    SPECULAR=.22;
}
